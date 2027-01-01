#include "..\script_component.hpp"

/*
 * File: fnc_initUIBridge.sqf
 * Author: IDSolutions
 * Date: 2026-03-10
 * Last Update: 2026-03-13
 * Public: No
 *
 * Description:
 * Initializes the org UI bridge for browser control state and event routing.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Org UI bridge object [HASHMAP OBJECT]
 *
 * Examples:
 * call forge_client_org_fnc_initUIBridge
 */

#pragma hemtt ignore_variables ["_self"]
private _webUIDeclarations = call EFUNC(common,initWebUIBridge);
private _webUIBridgeDeclaration = _webUIDeclarations get "bridgeDeclaration";

GVAR(OrgUIBridgeBaseClass) = compileFinal ([
    _webUIBridgeDeclaration,
    createHashMapFromArray [
    ["#type", "OrgUIBridgeBaseClass"],
    ["setPendingBrowserControl", compileFinal {
        params [["_control", controlNull, [controlNull]]];

        _self set ["pendingBrowserControl", _control];
        _control
    }],
    ["consumePendingBrowserControl", compileFinal {
        private _control = _self getOrDefault ["pendingBrowserControl", controlNull];
        _self set ["pendingBrowserControl", controlNull];

        _control
    }],
    ["getActiveBrowserControl", compileFinal {
        // The org page lives in the tablet (fnc_tabletApp); the control is
        // null once the tablet closes.
        private _control = uiNamespace getVariable [QGVAR(TabletCtrl), controlNull];
        _self call ["setActiveBrowserControl", [_control]];
        _control
    }],
    ["hasOpenScreen", compileFinal {
        private _screen = _self call ["getScreen", []];
        private _control = _self call ["getActiveBrowserControl", []];

        !(isNull _control) && { _screen call ["isReady", []] }
    }],
    ["requestHydrate", compileFinal {
        params [["_bridgeEvent", "org::sync", [""]]];

        if !(_self call ["hasOpenScreen", []]) exitWith { false };

        private _event = _bridgeEvent;
        if !(_event in ["org::login::success", "org::create::success", "org::sync"]) then {
            _event = "org::sync";
        };

        [SRPC(org,requestHydrateOrg), [getPlayerUID player, _event]] call CFUNC(serverEvent);
        true
    }],
    ["handleHydrateResponse", compileFinal {
        params [["_payload", createHashMap, [createHashMap]], ["_bridgeEvent", "org::sync", [""]]];

        if !(_self call ["hasOpenScreen", []]) exitWith { false };

        private _event = _bridgeEvent;
        if !(_event in ["org::login::success", "org::create::success", "org::sync"]) then {
            _event = "org::sync";
        };

        _self call ["resolvePictures", [_payload]];
        _self call ["sendEvent", [_event, _payload, _self call ["getActiveBrowserControl", []]]]
    }],
    ["resolvePictures", compileFinal {
        // Headquarters pictures can be files of the mission. Where those are
        // differs per computer, so the path is completed here.
        params [["_payload", createHashMap, [createHashMap]]];

        private _headquarters = (_payload getOrDefault ["portalData", createHashMap]) getOrDefault ["headquarters", createHashMap];
        private _entries = (_headquarters getOrDefault ["locations", []]) + (_headquarters getOrDefault ["upgrades", []]) + [_headquarters getOrDefault ["office", createHashMap]];
        // The pictures of rooms that look different in a building.
        private _roomTexts = [];
        { _roomTexts append values (_x getOrDefault ["roomTexts", createHashMap]); } forEach _entries;
        _entries append _roomTexts;
        {
            private _image = _x getOrDefault ["image", ""];
            private _missionImage = getMissionPath _image;
            if (_image isNotEqualTo "" && { fileExists _missionImage }) then { _x set ["image", _missionImage]; };
        } forEach _entries;
    }],
    ["handleLoginRequest", compileFinal {
        params [["_control", controlNull, [controlNull]]];

        _self call ["setActiveBrowserControl", [_control]];
        _self call ["requestHydrate", ["org::login::success"]];
    }],
    ["handleCreateRequest", compileFinal {
        params [["_control", controlNull, [controlNull]], ["_data", createHashMap, [createHashMap]]];

        private _orgName = _data getOrDefault ["orgName", ""];
        if (_orgName isEqualTo "") exitWith {
            _self call ["sendEvent", ["org::create::failure", createHashMapFromArray [
                ["message", "Enter an organization name."]
            ], _control]];
        };

        _self call ["setPendingBrowserControl", [_control]];
        [SRPC(org,requestCreateOrg), [getPlayerUID player, _orgName]] call CFUNC(serverEvent);
    }],
    ["handleCreateResponse", compileFinal {
        params [["_payload", createHashMap, [createHashMap]]];

        private _control = _self call ["consumePendingBrowserControl", []];
        private _success = _payload getOrDefault ["success", false];
        if (!_success) exitWith {
            if (isNull _control) exitWith {};

            _self call ["sendEvent", ["org::create::failure", createHashMapFromArray [
                ["message", _payload getOrDefault ["message", "Organization registration failed."]]
            ], _control]];
        };

        if !(isNull _control) then {
            _self call ["setActiveBrowserControl", [_control]];
        };

        _self call ["requestHydrate", ["org::create::success"]];
    }],
    ["handleDisbandResponse", compileFinal {
        params [["_payload", createHashMap, [createHashMap]]];

        private _eventName = if (_payload getOrDefault ["success", false]) then {
            ["org::portal::revoked", "org::disband::success"] select (_payload getOrDefault ["requester", false])
        } else {
            "org::disband::failure"
        };

        _self call ["sendEvent", [_eventName, _payload]];
    }],
    ["handleLeaveResponse", compileFinal {
        params [["_payload", createHashMap, [createHashMap]]];

        private _eventName = [
            "org::leave::failure",
            "org::leave::success"
        ] select (_payload getOrDefault ["success", false]);

        _self call ["sendEvent", [_eventName, _payload]];
    }],
    ["handleCreditLineResponse", compileFinal {
        params [["_payload", createHashMap, [createHashMap]]];

        private _eventName = [
            "org::credit::failure",
            "org::credit::success"
        ] select (_payload getOrDefault ["success", false]);

        _self call ["sendEvent", [_eventName, _payload]];

        if (_payload getOrDefault ["success", false]) then {
            private _memberUid = _payload getOrDefault ["memberUid", ""];
            if (_memberUid isNotEqualTo "") then {
                _self call ["sendEvent", ["org::member::creditUpdated", createHashMapFromArray [
                    ["amount", _payload getOrDefault ["amount", 0]],
                    ["memberName", _payload getOrDefault ["memberName", ""]],
                    ["memberUid", _memberUid]
                ]]];
            };
        };
    }],
    ["handleTreasuryResponse", compileFinal {
        params [["_payload", createHashMap, [createHashMap]]];

        private _eventName = [
            "org::treasury::failure",
            "org::treasury::success"
        ] select (_payload getOrDefault ["success", false]);

        _self call ["sendEvent", [_eventName, _payload]];
    }],
    ["handleInviteResponse", compileFinal {
        params [["_payload", createHashMap, [createHashMap]]];

        private _eventName = [
            "org::invite::failure",
            "org::invite::success"
        ] select (_payload getOrDefault ["success", false]);

        _self call ["sendEvent", [_eventName, _payload]];
    }],
    ["handleInviteDecisionResponse", compileFinal {
        params [["_payload", createHashMap, [createHashMap]]];

        private _eventName = [
            "org::invite::decision::failure",
            "org::invite::decision::success"
        ] select (_payload getOrDefault ["success", false]);

        _self call ["sendEvent", [_eventName, _payload]];
    }],
    ["requestDisband", compileFinal {
        [SRPC(org,requestDisbandOrg), [getPlayerUID player]] call CFUNC(serverEvent);
    }],
    ["requestLeave", compileFinal {
        [SRPC(org,requestLeaveOrg), [getPlayerUID player]] call CFUNC(serverEvent);
    }],
    ["requestCreditLine", compileFinal {
        params [["_data", createHashMap, [createHashMap]]];

        private _memberUid = _data getOrDefault ["memberUid", ""];
        private _memberName = _data getOrDefault ["memberName", ""];
        private _amount = _data getOrDefault ["amount", 0];

        [SRPC(org,requestAssignCreditLine), [getPlayerUID player, _memberUid, _memberName, _amount]] call CFUNC(serverEvent);
    }],
    ["requestPayroll", compileFinal {
        params [["_data", createHashMap, [createHashMap]]];

        private _amount = _data getOrDefault ["amount", 0];
        [SRPC(org,requestPayroll), [getPlayerUID player, _amount]] call CFUNC(serverEvent);
    }],
    ["requestTransferFunds", compileFinal {
        params [["_data", createHashMap, [createHashMap]]];

        private _memberUid = _data getOrDefault ["memberUid", ""];
        private _memberName = _data getOrDefault ["memberName", ""];
        private _amount = _data getOrDefault ["amount", 0];
        [SRPC(org,requestTreasuryTransfer), [getPlayerUID player, _memberUid, _memberName, _amount]] call CFUNC(serverEvent);
    }],
    ["requestInvite", compileFinal {
        params [["_data", createHashMap, [createHashMap]]];

        private _targetUid = _data getOrDefault ["targetUid", ""];
        private _targetName = _data getOrDefault ["targetName", ""];
        [SRPC(org,requestInviteOrgMember), [getPlayerUID player, _targetUid, _targetName]] call CFUNC(serverEvent);
    }],
    ["requestAcceptInvite", compileFinal {
        params [["_data", createHashMap, [createHashMap]]];

        private _orgID = _data getOrDefault ["orgId", ""];
        [SRPC(org,requestAcceptOrgInvite), [getPlayerUID player, _orgID]] call CFUNC(serverEvent);
    }],
    ["requestDeclineInvite", compileFinal {
        params [["_data", createHashMap, [createHashMap]]];

        private _orgID = _data getOrDefault ["orgId", ""];
        [SRPC(org,requestDeclineOrgInvite), [getPlayerUID player, _orgID]] call CFUNC(serverEvent);
    }],
    ["requestHeadquarters", compileFinal {
        // A room (upgrade), or an office (location and floor). credit: what
        // the current office is worth, when it is traded in for that one.
        params [["_data", createHashMap, [createHashMap]]];

        [SRPC(headquarters,requestPurchase), [
            getPlayerUID player,
            _data getOrDefault ["upgrade", ""],
            _data getOrDefault ["location", ""],
            _data getOrDefault ["floor", 0],
            _data getOrDefault ["credit", -1]
        ]] call CFUNC(serverEvent);
    }],
    ["requestHeadquartersSale", compileFinal {
        params [["_data", createHashMap, [createHashMap]]];

        [SRPC(headquarters,requestSale), [getPlayerUID player, _data getOrDefault ["credit", -1]]] call CFUNC(serverEvent);
    }],
    ["refreshPortal", compileFinal {
        _self call ["requestHydrate", ["org::sync"]]
    }]
]] call {
    params ["_base", "_child"];

    private _merged = +_base;
    { _merged set [_x, _y]; } forEach _child;
    _merged
});

GVAR(OrgUIBridge) = createHashMapObject [GVAR(OrgUIBridgeBaseClass), []];
true
