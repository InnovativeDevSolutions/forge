#include "..\script_component.hpp"

/*
 * File: fnc_initStandingService.sqf
 * Author: IDSolutions
 * Public: Yes
 *
 * Description:
 * Creates the standing service (forge_server_org_StandingService): each
 * organization's standing with WEST, EAST, GUER, CIV and the factions in
 * CfgForgeFactions, kept on the org record as "standings". It changes standing from contract outcomes, kills
 * and building destruction, drifts it back toward neutral, and applies its
 * effects: price multipliers, contract pay and fines, civilian tips and
 * civilian ambushes. Contract locks are checked by forge_server_task's
 * TaskStore.
 *
 * Settings come from CfgForgeStandings (mission first, then addon).
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Standing service object [HASHMAP OBJECT]
 *
 * Example:
 * call forge_server_org_fnc_initStandingService
 */

#pragma hemtt ignore_variables ["_self"]
GVAR(StandingService) = createHashMapObject [[
    ["#type", "StandingService"],
    ["#create", compileFinal {
        (call FUNC(getFactions)) params ["_order", "_factions"];
        _self set ["factions", _order];
        _self set ["factionData", _factions];
        _self set ["tipCounts", createHashMap];
        _self set ["ambushed", createHashMap];
        // taskID -> [civilians killed, buildings destroyed]
        _self set ["contractDamage", createHashMap];
        // taskID -> pay factor, fixed when the contract ends
        _self set ["contractPayFactors", createHashMap];
        _self set ["lastDrift", diag_tickTime];
        _self set ["lastEncounters", diag_tickTime];
    }],

    // --- Settings ----------------------------------------------------------

    ["config", compileFinal {
        params [["_name", "", [""]]];

        private _missionEntry = missionConfigFile >> "CfgForgeStandings" >> _name;
        if !(isNull _missionEntry) exitWith { _missionEntry };
        configFile >> "CfgForgeStandings" >> _name
    }],
    ["number", compileFinal {
        params [["_name", "", [""]], ["_default", 0, [0]]];

        private _entry = _self call ["config", [_name]];
        if (isNumber _entry) exitWith { getNumber _entry };
        _default
    }],
    ["text", compileFinal {
        params [["_name", "", [""]], ["_default", "", [""]]];

        private _entry = _self call ["config", [_name]];
        if (isText _entry) exitWith { getText _entry };
        _default
    }],
    ["list", compileFinal {
        params [["_name", "", [""]], ["_default", [], [[]]]];

        private _entry = _self call ["config", [_name]];
        if (isArray _entry) exitWith { getArray _entry };
        _default
    }],
    ["isEnabled", compileFinal {
        (_self call ["number", ["enabled", 1]]) isNotEqualTo 0
    }],

    // --- Factions ----------------------------------------------------------

    ["normalizeFaction", compileFinal {
        // A side or a faction name -> a faction id, or "".
        params [["_value", "", ["", west]]];

        [_value] call FUNC(resolveFaction)
    }],
    ["factionLabel", compileFinal {
        params [["_faction", "", [""]]];

        ((_self get "factionData") getOrDefault [_faction, createHashMap]) getOrDefault ["title", _faction]
    }],
    ["factionSide", compileFinal {
        // "WEST", "EAST", "GUER" or "CIV" for a faction id, or "".
        params [["_faction", "", [""]]];

        ((_self get "factionData") getOrDefault [_faction, createHashMap]) getOrDefault ["side", ""]
    }],
    ["civilianFaction", compileFinal {
        private _faction = _self call ["normalizeFaction", [_self call ["text", ["civilianFaction", "CIV"]]]];
        ["CIV", _faction] select (_faction isNotEqualTo "")
    }],
    ["unitFaction", compileFinal {
        // The faction a unit belongs to: forge_faction set on it or its
        // group, else the custom faction its class is a member of, else its
        // side. Returns [faction id, side name].
        params [["_unit", objNull, [objNull]]];

        // The group keeps its side after death; the config side is the fallback.
        private _group = group _unit;
        private _side = if (isNull _group) then {
            ["EAST", "WEST", "GUER", "CIV"] param [getNumber (configOf _unit >> "side"), ""]
        } else {
            _self call ["normalizeFaction", [side _group]]
        };

        private _tag = _unit getVariable ["forge_faction", ""];
        if (_tag isEqualTo "" && { !isNull _group }) then { _tag = _group getVariable ["forge_faction", ""]; };
        private _faction = _self call ["normalizeFaction", [_tag]];
        if (_faction isNotEqualTo "") exitWith { [_faction, _side] };

        _faction = [faction _unit, _side] call FUNC(factionForClass);
        if (_faction isEqualTo "CIV") then { _faction = _self call ["civilianFaction", []]; };
        [_faction, _side]
    }],
    ["visibleFactions", compileFinal {
        // Factions worth listing for these standings. A mission with custom
        // factions hides sides that are neutral and used for nothing else.
        params [["_standings", createHashMap, [createHashMap]]];

        private _factions = _self get "factions";
        private _data = _self get "factionData";
        if (_factions findIf { (_data get _x) get "custom" } < 0) exitWith { +_factions };

        private _used = ["storeFaction", "serviceFaction"] apply {
            _self call ["normalizeFaction", [_self call ["text", [_x, "CIV"]]]]
        };
        _used pushBack (_self call ["civilianFaction", []]);
        _factions select {
            ((_data get _x) get "custom") || { (_standings getOrDefault [_x, 0]) isNotEqualTo 0 } || { _x in _used }
        }
    }],
    ["tierName", compileFinal {
        params [["_value", 0, [0]]];

        (_self call ["tierBounds", []]) params ["_unfriendly", "_neutral", "_friendly", "_trusted"];

        if (_value >= _trusted) exitWith { "Trusted" };
        if (_value >= _friendly) exitWith { "Friendly" };
        if (_value >= _neutral) exitWith { "Neutral" };
        if (_value >= _unfriendly) exitWith { "Unfriendly" };
        "Hostile"
    }],
    ["tierBounds", compileFinal {
        // Lower bounds of Unfriendly, Neutral, Friendly and Trusted.
        private _tiers = _self call ["config", ["Tiers"]];
        [["unfriendly", -60], ["neutral", -20], ["friendly", 20], ["trusted", 60]] apply {
            _x params ["_name", "_default"];
            [_default, getNumber (_tiers >> _name)] select (isNumber (_tiers >> _name))
        }
    }],

    // --- Reading -----------------------------------------------------------

    ["orgIdForUid", compileFinal {
        params [["_uid", "", [""]]];

        if (_uid isEqualTo "") exitWith { "" };
        EGVAR(actor,ActorStore) call ["getOrganization", [_uid]]
    }],
    ["getStandings", compileFinal {
        // Every faction's standing for an org, 0 for ones it has none with.
        params [["_orgID", "", [""]]];

        private _result = createHashMap;
        { _result set [_x, 0]; } forEach (_self get "factions");
        if (_orgID isEqualTo "") exitWith { _result };

        private _stored = (GVAR(OrgStore) call ["loadById", [_orgID]]) getOrDefault ["standings", createHashMap];
        if (_stored isEqualType createHashMap) then {
            {
                if (_x in _result && { _y isEqualType 0 }) then { _result set [_x, _y]; };
            } forEach _stored;
        };
        _result
    }],
    ["get", compileFinal {
        params [["_orgID", "", [""]], ["_faction", "", [""]]];

        (_self call ["getStandings", [_orgID]]) getOrDefault [_faction, 0]
    }],
    ["priceMultiplier", compileFinal {
        // Price factor for a player's org dealing with a faction.
        params [["_uid", "", [""]], ["_faction", "", [""]]];

        if !(_self call ["isEnabled", []]) exitWith { 1 };
        _faction = _self call ["normalizeFaction", [_faction]];
        if (_faction isEqualTo "") exitWith { 1 };

        private _standing = _self call ["get", [_self call ["orgIdForUid", [_uid]], _faction]];
        0.5 max (1 - _standing * (_self call ["number", ["pricePerPoint", 0.0015]])) min 1.5
    }],

    // --- Changing ----------------------------------------------------------

    ["adjust", compileFinal {
        // Adds _changes (faction -> delta) to an org's standings. Returns the
        // new standings, or an empty hashmap when nothing was applied.
        // _save writes the org to the database now; otherwise the next
        // autosave or disconnect does.
        // Without a pause, so nothing else changes the organization between
        // reading it and writing it back.
        if (canSuspend) exitWith {
            private _applied = createHashMap;
            isNil { _applied = _self call ["adjust", _this]; };
            _applied
        };

        params [
            ["_orgID", "", [""]],
            ["_changes", createHashMap, [createHashMap]],
            ["_save", false, [false]]
        ];

        if (_orgID isEqualTo "" || { _changes isEqualTo createHashMap }) exitWith { createHashMap };
        if !(_self call ["isEnabled", []]) exitWith { createHashMap };

        private _org = GVAR(OrgStore) call ["loadById", [_orgID]];
        if (_org isEqualTo createHashMap) exitWith { createHashMap };

        private _limit = _self call ["number", ["limit", 100]];
        private _standings = _self call ["getStandings", [_orgID]];
        private _changed = false;
        {
            private _faction = _self call ["normalizeFaction", [_x]];
            if (_faction isEqualTo "" || { !(_y isEqualType 0) } || { _y isEqualTo 0 }) then { continue; };

            private _current = _standings getOrDefault [_faction, 0];
            // Whole numbers only: the record stores integers.
            private _next = round ((-_limit) max (_current + _y) min _limit);
            if (_next isNotEqualTo _current) then {
                _standings set [_faction, _next];
                _changed = true;
            };
        } forEach _changes;

        if !(_changed) exitWith { createHashMap };

        // Keep only non-neutral factions on the record, and leave ones this
        // mission does not define as they were: another mission may use them.
        private _stored = _org getOrDefault ["standings", createHashMap];
        _stored = if (_stored isEqualType createHashMap) then { +_stored } else { createHashMap };
        {
            if (_y isEqualTo 0) then { _stored deleteAt _x; } else { _stored set [_x, _y]; };
        } forEach _standings;
        _org set ["standings", _stored];

        private _updated = GVAR(OrgStore) call ["callHotOrg", ["org:hot:override", [_orgID, toJSON _org]]];
        if (_updated isEqualTo createHashMap) exitWith {
            ["ERROR", format ["Failed to update standings for organization %1.", _orgID]] call EFUNC(common,log);
            createHashMap
        };

        [GVAR(OrgStore) call ["getSyncUids", [_org]], createHashMapFromArray [["standings", +_standings]]] call GVAR(RequestOrgSync);

        if (_save && { (GVAR(OrgStore) call ["saveById", [_orgID]]) isEqualTo createHashMap }) then {
            ["ERROR", format ["Standings for organization %1 changed, but the durable save failed.", _orgID]] call EFUNC(common,log);
        };

        _standings
    }],
    ["describeChanges", compileFinal {
        // "Civilians +6, OPFOR -3"
        params [["_changes", createHashMap, [createHashMap]]];

        private _parts = [];
        {
            if (_y isEqualTo 0) then { continue; };
            _parts pushBack format ["%1 %2%3", _self call ["factionLabel", [_x]], ["", "+"] select (_y > 0), _y];
        } forEach _changes;
        _parts joinString ", "
    }],
    ["applyContractOutcome", compileFinal {
        params [
            ["_orgID", "", [""]],
            ["_issuer", "", [""]],
            ["_target", "", [""]],
            ["_succeeded", false, [false]],
            ["_notifyUids", [], [[]]],
            ["_title", "Contract", [""]]
        ];

        _issuer = _self call ["normalizeFaction", [_issuer]];
        _target = _self call ["normalizeFaction", [_target]];

        private _changes = createHashMap;
        if (_succeeded) then {
            if (_issuer isNotEqualTo "") then {
                _changes set [_issuer, _self call ["number", ["contractSuccessIssuer", 6]]];
            };
            if (_target isNotEqualTo "" && { _target isNotEqualTo _issuer }) then {
                _changes set [_target, _self call ["number", ["contractSuccessTarget", -3]]];
            };
            private _rivalDelta = _self call ["number", ["contractSuccessRival", -3]];
            {
                if !(_x in _changes) then { _changes set [_x, _rivalDelta]; };
            } forEach (((_self get "factionData") getOrDefault [_issuer, createHashMap]) getOrDefault ["rivals", []]);
        } else {
            if (_issuer isNotEqualTo "") then {
                _changes set [_issuer, _self call ["number", ["contractFailIssuer", -4]]];
            };
        };

        if ((_self call ["adjust", [_orgID, _changes, true]]) isEqualTo createHashMap) exitWith { false };

        private _summary = _self call ["describeChanges", [_changes]];
        if (_summary isNotEqualTo "" && { _notifyUids isNotEqualTo [] }) then {
            [_notifyUids, "info", "Standing", format ["%1: %2", _title, _summary]] call GVAR(RequestNotification);
        };
        true
    }],

    // --- Contract pay ------------------------------------------------------

    ["payFactor", compileFinal {
        // Contract pay factor for an org working for an issuer.
        params [["_orgID", "", [""]], ["_issuer", "", [""]]];

        if !(_self call ["isEnabled", []]) exitWith { 1 };
        _issuer = _self call ["normalizeFaction", [_issuer]];
        if (_issuer isEqualTo "") exitWith { 1 };

        private _standing = _self call ["get", [_orgID, _issuer]];
        0.5 max (1 + _standing * (_self call ["number", ["payPerPoint", 0.0025]])) min 1.5
    }],
    ["lockContractPay", compileFinal {
        // Fixes the pay factor before the outcome changes the standing.
        params [["_taskID", "", [""]], ["_orgID", "", [""]], ["_issuer", "", [""]]];

        (_self get "contractPayFactors") set [_taskID, _self call ["payFactor", [_orgID, _issuer]]];
    }],
    ["settleContractPay", compileFinal {
        // What a contract pays after standing and fines. Returns paid, fine
        // and a note describing both ("" when the pay is unchanged).
        params [["_taskID", "", [""]], ["_orgID", "", [""]], ["_issuer", "", [""]], ["_funds", 0, [0]]];

        private _factor = (_self get "contractPayFactors") getOrDefault [_taskID, _self call ["payFactor", [_orgID, _issuer]]];
        private _gross = round (_funds * _factor);

        ((_self get "contractDamage") getOrDefault [_taskID, [0, 0]]) params ["_civilians", "_buildings"];
        private _share = _civilians * (_self call ["number", ["fineCivilianShare", 0.1]])
            + _buildings * (_self call ["number", ["fineBuildingShare", 0.03]]);
        _share = 0 max _share min (1 min (_self call ["number", ["maxFineShare", 0.5]]));
        private _fine = round (_gross * _share);

        private _notes = [];
        private _percent = round ((_factor - 1) * 100);
        if (_percent isNotEqualTo 0) then {
            _notes pushBack (format ["standing %1%2", ["", "+"] select (_percent > 0), _percent] + "%");
        };
        if (_fine > 0) then {
            private _damage = [];
            if (_civilians > 0) then {
                _damage pushBack format ["%1 %2 killed", _civilians, ["civilians", "civilian"] select (_civilians isEqualTo 1)];
            };
            if (_buildings > 0) then {
                _damage pushBack format ["%1 %2 destroyed", _buildings, ["buildings", "building"] select (_buildings isEqualTo 1)];
            };
            _notes pushBack format ["fined $%1 for %2", [_fine] call EFUNC(common,formatNumber), _damage joinString " and "];
        };

        createHashMapFromArray [
            ["paid", _gross - _fine],
            ["fine", _fine],
            ["note", _notes joinString ", "]
        ]
    }],
    ["forgetContract", compileFinal {
        params [["_taskID", "", [""]]];

        (_self get "contractDamage") deleteAt _taskID;
        (_self get "contractPayFactors") deleteAt _taskID;
    }],
    ["findContractFor", compileFinal {
        // The active contract a player is working on: one assigned to their
        // group, or one of their org's that they have taken part in. The
        // nearest to _position wins. Returns "" when there is none.
        params [["_player", objNull, [objNull]], ["_orgID", "", [""]], ["_position", [0, 0, 0], [[]]]];

        if (isNull _player || { isNil QEGVAR(task,TaskStore) }) exitWith { "" };

        private _uid = getPlayerUID _player;
        private _groupRepository = if (isNil QEGVAR(cad,CadStore)) then { createHashMap } else { EGVAR(cad,CadStore) get "GroupRepository" };
        private _best = "";
        private _bestDistance = 1e10;
        {
            if ((toLowerANSI (_x getOrDefault ["status", ""])) isNotEqualTo "active") then { continue; };
            private _taskID = _x getOrDefault ["taskId", _x getOrDefault ["taskID", ""]];
            if (_taskID isEqualTo "") then { continue; };

            private _groupID = _x getOrDefault ["assignedGroupId", ""];
            private _isWorking = _groupID isNotEqualTo ""
                && { _groupRepository isNotEqualTo createHashMap }
                && { (_groupRepository call ["findGroup", [_groupID]]) isEqualTo group _player };
            if (!_isWorking && { _uid in (EGVAR(task,TaskStore) call ["getTaskParticipantUids", [_taskID]]) }) then {
                // Another org's players must not be able to run up its fines.
                _isWorking = ((EGVAR(task,TaskStore) call ["resolveRewardContext", [_taskID]]) getOrDefault ["orgID", ""]) isEqualTo _orgID;
            };
            if !(_isWorking) then { continue; };

            private _taskPosition = _x getOrDefault ["position", []];
            private _distance = if (_taskPosition isEqualType [] && { count _taskPosition >= 2 }) then { _taskPosition distance2D _position } else { 1e9 };
            if (_distance < _bestDistance) then {
                _best = _taskID;
                _bestDistance = _distance;
            };
        } forEach (EGVAR(task,TaskStore) call ["getActiveTaskCatalog", []]);
        _best
    }],
    ["recordDamage", compileFinal {
        // Counts civilian damage against the player's contract. _index is 0
        // for a civilian, 1 for a building. Returns text for the notification.
        params [["_player", objNull, [objNull]], ["_orgID", "", [""]], ["_position", [0, 0, 0], [[]]], ["_index", 0, [0]]];

        private _taskID = _self call ["findContractFor", [_player, _orgID, _position]];
        if (_taskID isEqualTo "") exitWith { "" };

        private _damage = (_self get "contractDamage") getOrDefault [_taskID, [0, 0], true];
        _damage set [_index, (_damage select _index) + 1];

        private _share = [["fineCivilianShare", 0.1], ["fineBuildingShare", 0.03]] select _index;
        _share = _self call ["number", _share];
        if (_share <= 0) exitWith { "" };
        format [". Contract pay -%1", round (_share * 100)] + "%"
    }],
    ["isContractTarget", compileFinal {
        // Whether a contract asks for this person or object to be attacked.
        params [["_entity", objNull, [objNull]]];

        if (isNil QEGVAR(task,TaskStore)) exitWith { false };
        ["targets", "hvts", "shooters"] findIf {
            (EGVAR(task,TaskStore) call ["findTaskEntityOwner", [_x, _entity]]) isNotEqualTo ""
        } >= 0
    }],
    ["isRealBuilding", compileFinal {
        params [["_object", objNull, [objNull]]];

        (boundingBoxReal _object) params ["_min", "_max"];
        private _size = _max vectorDiff _min;
        (_size select 0) * (_size select 1) >= (_self call ["number", ["minBuildingArea", 20]])
    }],

    // --- Kills -------------------------------------------------------------

    ["resolveKiller", compileFinal {
        params [["_unit", objNull, [objNull]], ["_killer", objNull, [objNull]], ["_instigator", objNull, [objNull]]];

        private _shooter = _instigator;
        if (isNull _shooter) then { _shooter = effectiveCommander _killer; };
        if (isNull _shooter || { _shooter isEqualTo _unit }) then {
            // ACE medical deaths report the unit itself as the killer.
            _shooter = _unit getVariable ["ace_medical_lastInstigator", objNull];
        };
        if (isNull _shooter || { _shooter isEqualTo _unit } || { !isPlayer _shooter }) exitWith { objNull };
        _shooter
    }],
    ["onEntityKilled", compileFinal {
        params [["_unit", objNull, [objNull]], ["_killer", objNull, [objNull]], ["_instigator", objNull, [objNull]]];

        if (isNull _unit || { !(_self call ["isEnabled", []]) }) exitWith {};

        private _isMan = _unit isKindOf "CAManBase";
        private _isBuilding = !_isMan && { _unit isKindOf "Building" };
        if !(_isMan || _isBuilding) exitWith {};
        if (_isMan && { isPlayer _unit }) exitWith {};
        if (_isBuilding && { !(_self call ["isRealBuilding", [_unit]]) }) exitWith {};

        private _shooter = _self call ["resolveKiller", [_unit, _killer, _instigator]];
        if (isNull _shooter) exitWith {};

        private _uid = getPlayerUID _shooter;
        private _orgID = _self call ["orgIdForUid", [_uid]];
        if (_orgID isEqualTo "") exitWith {};

        if (_isBuilding) exitWith {
            if (_self call ["isContractTarget", [_unit]]) exitWith {};

            private _fineText = _self call ["recordDamage", [_shooter, _orgID, getPosATL _unit, 1]];
            private _delta = _self call ["number", ["destroyBuilding", -3]];
            private _faction = _self call ["civilianFaction", []];
            private _changed = (_self call ["adjust", [_orgID, createHashMapFromArray [[_faction, _delta]], false]]) isNotEqualTo createHashMap;
            if (_changed || { _fineText isNotEqualTo "" }) then {
                [[_uid], "warning", "Standing", format ["Property destroyed: %1 %2%3", _self call ["factionLabel", [_faction]], _delta, _fineText]] call GVAR(RequestNotification);
            };
        };

        (_self call ["unitFaction", [_unit]]) params ["_faction", "_side"];
        if (_faction isEqualTo "") exitWith {};

        if (_side isEqualTo "CIV") exitWith {
            if (_self call ["isContractTarget", [_unit]]) exitWith {};

            private _fineText = _self call ["recordDamage", [_shooter, _orgID, getPosATL _unit, 0]];
            private _delta = _self call ["number", ["killCivilian", -10]];
            private _changed = (_self call ["adjust", [_orgID, createHashMapFromArray [[_faction, _delta]], false]]) isNotEqualTo createHashMap;
            if (_changed || { _fineText isNotEqualTo "" }) then {
                [[_uid], "danger", "Standing", format ["Civilian killed: %1 %2%3", _self call ["factionLabel", [_faction]], _delta, _fineText]] call GVAR(RequestNotification);
            };
        };

        // Combat kills are frequent, so they change standing quietly.
        _self call ["adjust", [_orgID, createHashMapFromArray [[_faction, _self call ["number", ["killUnit", -1]]]], false]];
    }],
    ["drift", compileFinal {
        // Moves every online player's org a step back toward neutral.
        private _step = _self call ["number", ["driftStep", 2]];
        if (_step <= 0) exitWith {};

        private _orgIDs = [];
        { _orgIDs pushBackUnique (_self call ["orgIdForUid", [getPlayerUID _x]]); } forEach allPlayers;

        {
            if (_x isEqualTo "") then { continue; };
            private _changes = createHashMap;
            {
                if (_y > 0) then { _changes set [_x, -(_step min _y)]; };
                if (_y < 0) then { _changes set [_x, _step min (-_y)]; };
            } forEach (_self call ["getStandings", [_x]]);
            _self call ["adjust", [_x, _changes, false]];
        } forEach _orgIDs;
    }],

    // --- Encounters --------------------------------------------------------

    ["activeContracts", compileFinal {
        // [taskID, entry, group] for active contracts that have a group.
        if (isNil QEGVAR(task,TaskStore) || { isNil QEGVAR(cad,CadStore) }) exitWith { [] };

        private _groupRepository = EGVAR(cad,CadStore) get "GroupRepository";
        private _result = [];
        {
            if ((toLowerANSI (_x getOrDefault ["status", ""])) isNotEqualTo "active") then { continue; };
            private _groupID = _x getOrDefault ["assignedGroupId", ""];
            if (_groupID isEqualTo "") then { continue; };

            private _group = _groupRepository call ["findGroup", [_groupID]];
            if (isNull _group) then { continue; };
            _result pushBack [_x getOrDefault ["taskId", _x getOrDefault ["taskID", ""]], _x, _group];
        } forEach (EGVAR(task,TaskStore) call ["getActiveTaskCatalog", []]);
        _result
    }],
    ["checkEncounters", compileFinal {
        private _tipStanding = _self call ["number", ["tipStanding", 40]];
        private _ambushStanding = _self call ["number", ["ambushStanding", -40]];

        {
            _x params ["_taskID", "_entry", "_group"];

            private _players = (units _group) select { isPlayer _x && { alive _x } };
            if (_players isEqualTo []) then { continue; };

            private _civilian = _self call ["get", [_self call ["orgIdForUid", [getPlayerUID (leader _group)]], _self call ["civilianFaction", []]]];
            if (_civilian >= _tipStanding) then {
                _self call ["tryTip", [_taskID, _entry, _players]];
            };
            if (_civilian <= _ambushStanding) then {
                _self call ["tryAmbush", [_taskID, _entry, _group, _players]];
            };
        } forEach (_self call ["activeContracts", []]);

        // Forget contracts that are no longer active.
        private _activeIDs = (_self call ["activeContracts", []]) apply { _x select 0 };
        { if !(_x in _activeIDs) then { (_self get "tipCounts") deleteAt _x; }; } forEach keys (_self get "tipCounts");
        { if !(_x in _activeIDs) then { (_self get "ambushed") deleteAt _x; }; } forEach keys (_self get "ambushed");
    }],
    ["tryTip", compileFinal {
        params [["_taskID", "", [""]], ["_entry", createHashMap, [createHashMap]], ["_players", [], [[]]]];

        private _tipCounts = _self get "tipCounts";
        private _given = _tipCounts getOrDefault [_taskID, 0];
        if (_given >= (_self call ["number", ["tipsPerContract", 2]])) exitWith {};
        if (random 1 >= (_self call ["number", ["tipChance", 0.35]])) exitWith {};

        private _position = _entry getOrDefault ["position", []];
        if !(_position isEqualType [] && { count _position >= 2 }) exitWith {};

        private _enemySide = _self call ["factionSide", [_self call ["normalizeFaction", [_entry getOrDefault ["target", ""]]]]];
        if (_enemySide isEqualTo "") then {
            _enemySide = _self call ["normalizeFaction", [missionNamespace getVariable ["ENEMY_SIDE", east]]];
        };

        private _hostiles = (_position nearEntities ["CAManBase", _self call ["number", ["tipRadius", 600]]]) select {
            alive _x && { !isPlayer _x } && { (_self call ["normalizeFaction", [side group _x]]) isEqualTo _enemySide }
        };
        if (_hostiles isEqualTo []) exitWith {};

        private _spotted = selectRandom _hostiles;
        private _nearby = { _x distance2D _spotted < 75 } count _hostiles;
        _tipCounts set [_taskID, _given + 1];

        [
            _players apply { getPlayerUID _x },
            "info",
            "Civilian tip",
            format ["Locals report %1 hostile%2 near grid %3.", _nearby, ["s", ""] select (_nearby isEqualTo 1), mapGridPosition _spotted]
        ] call GVAR(RequestNotification);
    }],
    ["tryAmbush", compileFinal {
        params [["_taskID", "", [""]], ["_entry", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_players", [], [[]]]];

        private _ambushed = _self get "ambushed";
        if (_taskID in _ambushed) exitWith {};
        if (random 1 >= (_self call ["number", ["ambushChance", 0.35]])) exitWith {};
        _ambushed set [_taskID, true];

        private _target = selectRandom _players;
        (_self call ["list", ["ambushUnits", [2, 4]]]) params [["_minUnits", 2, [0]], ["_maxUnits", 4, [0]]];
        (_self call ["list", ["ambushDistance", [120, 220]]]) params [["_minDistance", 120, [0]], ["_maxDistance", 220, [0]]];
        private _classes = _self call ["list", ["ambushClasses", ["C_man_1"]]];
        private _weapons = _self call ["list", ["ambushWeapons", [["hgun_Rook40_F", "16Rnd_9x21_Mag"]]]];

        private _side = missionNamespace getVariable ["ENEMY_SIDE", east];
        if !(_side isEqualType east) then { _side = east; };
        private _ambushGroup = createGroup [_side, true];

        private _center = _target getPos [_minDistance + random (_maxDistance - _minDistance), random 360];
        private _spawn = [_center, 0, 40, 2, 0, 0.5, 0, [], [_center, _center]] call BFUNC(findSafePos);
        private _count = _minUnits + floor random ((_maxUnits - _minUnits) + 1);

        for "_i" from 1 to _count do {
            private _unit = _ambushGroup createUnit [selectRandom _classes, _spawn, [], 8, "NONE"];
            (selectRandom _weapons) params [["_weapon", "", [""]], ["_magazine", "", [""]]];
            if (_magazine isNotEqualTo "") then { _unit addMagazines [_magazine, 3]; };
            if (_weapon isNotEqualTo "") then { _unit addWeapon _weapon; };
        };

        _ambushGroup setBehaviour "AWARE";
        _ambushGroup setCombatMode "RED";
        private _waypoint = _ambushGroup addWaypoint [getPosATL _target, 0];
        _waypoint setWaypointType "SAD";

        [{
            { deleteVehicle _x; } forEach units _this;
            deleteGroup _this;
        }, _ambushGroup, _self call ["number", ["ambushLifetime", 900]]] call CFUNC(waitAndExecute);

        ["INFO", format ["Civilian ambush of %1 units spawned for contract %2.", _count, _taskID]] call EFUNC(common,log);
        [
            _players apply { getPlayerUID _x },
            "danger",
            "Civilians",
            "Armed locals are moving on your position. Your organization is hated here."
        ] call GVAR(RequestNotification);
    }],

    // --- Loop --------------------------------------------------------------

    ["tick", compileFinal {
        // Called every few seconds from postInit.
        if !(_self call ["isEnabled", []]) exitWith {};

        private _now = diag_tickTime;
        if (_now - (_self get "lastDrift") >= (_self call ["number", ["driftInterval", 1800]])) then {
            _self set ["lastDrift", _now];
            _self call ["drift", []];
        };
        if (_now - (_self get "lastEncounters") >= (_self call ["number", ["encounterInterval", 240]])) then {
            _self set ["lastEncounters", _now];
            _self call ["checkEncounters", []];
        };
    }]
]];

GVAR(StandingService)
