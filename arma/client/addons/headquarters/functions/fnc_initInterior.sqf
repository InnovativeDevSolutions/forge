#include "..\script_component.hpp"

/*
 * File: fnc_initInterior.sqf
 * Author: IDSolutions
 * Date: 2027-01-01
 * Public: No
 *
 * Description:
 * Initializes the interior: the furniture, the organization's name and the
 * floor number in the office the player is in. All of it exists on this
 * computer only. The server owns the empty office (the shell) and tells in
 * its state variable which rooms were bought.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Interior [HASHMAP OBJECT]
 *
 * Example:
 * call forge_client_headquarters_fnc_initInterior
 */

#define STATE_VARIABLE "forge_server_headquarters_state"

#pragma hemtt ignore_variables ["_self"]
GVAR(Interior) = createHashMapObject [[
    ["#type", "Interior"],
    ["#create", compileFinal { _self call ["reset", []]; }],
    ["reset", compileFinal {
        _self set ["shell", objNull]; // the office the player is in
        _self set ["config", configNull];
        _self set ["rooms", createHashMap]; // room -> [is bought, its objects]
        _self set ["owned", []];
        _self set ["letters", createHashMap]; // "name" and "number" -> objects
        _self set ["shown", ["", -1]]; // the name and number on the wall
        _self set ["readers", createHashMap]; // door number -> key card readers
    }],

    // --- Positions ---------------------------------------------------------

    ["toWorld", compileFinal {
        // ASL position of {right, forward, up} in the office.
        params ["_place"];
        (_self get "shell") modelToWorldWorld _place
    }],
    ["toOffice", compileFinal {
        // {right, forward, up} in the office of an ASL position.
        params ["_position"];
        (_self get "shell") worldToModel ASLToAGL _position
    }],
    ["toDirection", compileFinal {
        params ["_angle"];
        (_self get "shell") vectorModelToWorld [sin _angle, cos _angle, 0]
    }],
    ["isInside", compileFinal {
        // Whether an ASL position is in the office, with _margin meters to
        // spare.
        params ["_position", ["_margin", 0, [0]]];

        if (isNull (_self get "shell")) exitWith { false };
        getArray ((_self get "config") >> "size") params ["_width", "_depth", "_height"];
        (_self call ["toOffice", [_position]]) params ["_x", "_y", "_z"];
        abs _x < _width / 2 + _margin && { abs _y < _depth / 2 + _margin } && { _z > -1 - _margin } && { _z < _height + _margin }
    }],

    // --- Objects -----------------------------------------------------------

    ["place", compileFinal {
        // One item of an interior: class, right, forward, up, direction, pose.
        // The objects it became, at most the item and its shadow.
        params ["_class", "_x", "_y", ["_z", 0, [0]], ["_angle", 0, [0]], ["_pose", "", [""]]];

        private _config = configFile >> "CfgVehicles" >> _class;
        if !(isClass _config) exitWith {
            diag_log format ["[FORGE:Client:Headquarters] Missing furniture: %1", _class];
            []
        };

        private _position = _self call ["toWorld", [[_x, _y, _z]]];
        private _direction = _self call ["toDirection", [_angle]];
        private _isOurs = _class find "Forge_" == 0;

        // Vests and helmets on a stand have no class of their own to place.
        if (_class find "Forge_Gear_" == 0) exitWith {
            private _gear = createSimpleObject [_class, _position, true];
            _gear setVectorDirAndUp [_direction, [0, 0, 1]];
            [_gear]
        };

        private _object = _class createVehicleLocal [0, 0, 0];
        _object allowDamage false;
        // Furniture with doors or other moving parts says so in its class.
        if (getNumber (_config >> "forge_moves") <= 0) then { _object enableSimulation false; };

        private _isUpright = _pose isEqualTo "" && { _class find "Weapon_" == 0 };
        if (_pose isNotEqualTo "" || _isUpright) exitWith {
            // Weapons: lying, hanging on a wall, or standing in a rack. Turning
            // one moves it, so it is put in place twice.
            private _dirAndUp = [[_direction, [0, 0, 1]], [[0, 0, 1], _direction]] select (_pose isEqualTo "side");
            if (_isUpright) then { _dirAndUp = [_self call ["toDirection", [_angle + 90]], _direction]; };
            _object setPosASL _position;
            _object setVectorDirAndUp _dirAndUp;
            _object setPosASL _position;
            [_object]
        };

        _object setVectorDirAndUp [_direction, [0, 0, 1]];
        // Our models start at the floor, the game's at their middle.
        private _bottom = [(0 boundingBoxReal _object) select 0 select 2, 0] select _isOurs;
        _object setPosWorld (_position vectorAdd [0, 0, -_bottom]);

        // The soft shadow under our furniture is a model of its own.
        private _path = (getText (_config >> "model")) splitString "\/";
        if (!_isOurs || { _path isEqualTo [] }) exitWith { [_object] };
        private _file = _path deleteAt (count _path - 1);
        private _shadowPath = ((_path + ["contact_" + _file]) joinString "\") + (["", ".p3d"] select (_file find ".p3d" < 0));
        if !(fileExists _shadowPath) exitWith { [_object] };
        private _shadow = createSimpleObject [_shadowPath, [0, 0, 0], true];
        _shadow setVectorDirAndUp [_direction, [0, 0, 1]];
        _shadow setPosWorld _position;
        [_object, _shadow]
    }],
    ["findObjects", compileFinal {
        // Objects in a room whose class starts with _class.
        params ["_room", "_class"];
        (((_self get "rooms") getOrDefault [_room, [false, []]]) select 1) select { typeOf _x find _class == 0 }
    }],
    ["owns", compileFinal {
        // "" is the part everybody has.
        params [["_room", "", [""]]];
        _room isEqualTo "" || { toLowerANSI _room in (_self get "owned") }
    }],

    // --- Furnishing --------------------------------------------------------

    ["build", compileFinal {
        // Furnishes the office of _shell.
        params [["_shell", objNull, [objNull]]];

        _self call ["clear", []];
        (_shell getVariable [STATE_VARIABLE, []]) params [["_interior", "", [""]]];
        _self set ["shell", _shell];
        _self set ["config", configFile >> "CfgForgeInteriors" >> _interior];

        private _readers = _self get "readers";
        {
            private _up = ((getArray (_x >> "position")) param [2, 0]) + 1.1;
            private _objects = [];
            {
                _x params ["_right", "_forward", "_angle"];
                _objects append (_self call ["place", ["Forge_DoorKeypad", _right, _forward, _up, _angle]]);
            } forEach getArray (_x >> "readers");
            if (_objects isNotEqualTo []) then { _readers set [(configName _x) select [5], _objects]; };
        } forEach ("true" configClasses ((_self get "config") >> "Doors"));

        _self call ["update", []];
    }],
    ["update", compileFinal {
        // Follows the shell's state: rooms, name, number, locks and blinds.
        private _shell = _self get "shell";
        if (isNull _shell) exitWith {};
        (_shell getVariable [STATE_VARIABLE, []]) params ["", ["_name", "", [""]], ["_floor", 0, [0]], ["_owned", [], [[]]], ["_entranceImage", "", [""]]];

        _self set ["owned", _owned];
        private _rooms = _self get "rooms";
        {
            private _room = toLowerANSI configName _x;
            private _isOwned = _room isEqualTo "base" || { _room in _owned };
            (_rooms getOrDefault [_room, [objNull, []]]) params ["_wasOwned", "_objects"];
            if (_isOwned isEqualTo _wasOwned) then { continue; };

            deleteVehicle _objects;
            _objects = [];
            { _objects append (_self call ["place", _x]); } forEach getArray (_x >> (["unowned", "items"] select _isOwned));
            // The building's own entrance on the screen of the security desk.
            if (_entranceImage isNotEqualTo "") then {
                { _x setObjectTexture [0, _entranceImage]; } forEach (_objects select { typeOf _x find "Forge_SecurityDesk" == 0 });
            };
            _rooms set [_room, [_isOwned, _objects]];
        } forEach ("true" configClasses ((_self get "config") >> "Rooms"));

        if ((_self get "shown") isNotEqualTo [_name, _floor]) then {
            _self set ["shown", [_name, _floor]];
            _self call ["showName", [_name]];
            _self call ["showNumber", [str _floor]];
        };

        {
            private _isLocked = _shell getVariable [format ["forge_headquarters_locked_%1", _x], false];
            private _color = ["0.1,1,0.25", "1,0.08,0.05"] select _isLocked;
            { _x setObjectTexture [0, format ["#(argb,8,8,3)color(%1,1,co)", _color]]; } forEach _y;
        } forEach (_self get "readers");

        private _phase = [0, 1] select (_shell getVariable [QGVAR(blinds), false]);
        {
            if (_x getVariable [QGVAR(phase), 0] isNotEqualTo _phase) then {
                _x setVariable [QGVAR(phase), _phase];
                _x animateSource ["blind_source", _phase];
            };
        } forEach (_self call ["findBlinds", []]);
    }],
    ["clear", compileFinal {
        // Takes all furniture away again.
        { deleteVehicle (_y select 1); } forEach (_self get "rooms");
        { deleteVehicle _y; } forEach (_self get "letters");
        { deleteVehicle _y; } forEach (_self get "readers");
        _self call ["reset", []];
    }],

    // --- Blinds ------------------------------------------------------------

    ["findBlinds", compileFinal {
        _self call ["findObjects", [getText ((_self get "config") >> "Blinds" >> "room"), "Forge_Blind"]]
    }],
    ["blindsDown", compileFinal {
        // How far the blinds are down, 0 to 1.
        private _blinds = _self call ["findBlinds", []];
        if (_blinds isEqualTo []) exitWith { 0 };
        (_blinds select 0) animationSourcePhase "blind_source"
    }],
    ["isAtBlinds", compileFinal {
        // Whether the player is in the room with the blinds.
        private _config = (_self get "config") >> "Blinds";
        if (!isClass _config || { !(_self call ["owns", [getText (_config >> "room")]]) }) exitWith { false };
        GVAR(Ambience) call ["isInBox", [_self call ["toOffice", [eyePos player]], getArray (_config >> "box")]]
    }],
    ["toggleBlinds", compileFinal {
        // For everybody in the office.
        private _shell = _self get "shell";
        _shell setVariable [QGVAR(blinds), !(_shell getVariable [QGVAR(blinds), false]), true];
        _self call ["update", []];
    }],

    // --- Letters on the wall -----------------------------------------------

    ["codesOf", compileFinal {
        // Character codes of the capitals we have a model for.
        params ["_text"];

        private _widths = _self call ["letterWidths", []];
        private _codes = [];
        {
            private _code = _x;
            if (_code >= 97 && { _code <= 122 } || { _code >= 224 && { _code <= 254 } && { _code != 247 } }) then { _code = _code - 32; };
            if (_code == 223) then { _codes append [83, 83]; } else {
                if (_code in _widths) then { _codes pushBack _code; };
            };
        } forEach toArray _text;
        _codes
    }],
    ["letterWidths", compileFinal {
        // Character code -> width, for capitals of 1 m high.
        if ("widths" in _self) exitWith { _self get "widths" };
        private _widths = createHashMapFromArray getArray (configFile >> "CfgForgeLetters" >> "widths");
        _self set ["widths", _widths];
        _widths
    }],
    ["measure", compileFinal {
        params ["_codes", "_gap"];
        private _widths = _self call ["letterWidths", []];
        private _width = -_gap;
        { _width = _width + (_widths get _x) + _gap; } forEach _codes;
        _width
    }],
    ["writeLine", compileFinal {
        // Letters of _size high, with their middle at _middle.
        params ["_codes", "_middle", "_angle", "_size", "_gap"];

        private _widths = _self call ["letterWidths", []];
        private _along = [-cos _angle, sin _angle, 0]; // to the right for the reader
        private _offset = -_size * (_self call ["measure", [_codes, _gap]]) / 2;
        private _objects = [];
        {
            private _width = (_widths get _x) * _size;
            if (_x != 32) then {
                private _letter = createSimpleObject [format [getText (configFile >> "CfgForgeLetters" >> "model"), _x], [0, 0, 0], true];
                _letter setVectorDirAndUp [_self call ["toDirection", [_angle]], [0, 0, 1]];
                _letter setPosWorld (_self call ["toWorld", [_middle vectorAdd (_along vectorMultiply (_offset + _width / 2))]]);
                _letter setObjectScale _size;
                _objects pushBack _letter;
            };
            _offset = _offset + _width + _gap * _size;
        } forEach _codes;
        _objects
    }],
    ["showName", compileFinal {
        // As large as fits. A long name gets smaller letters, or two lines.
        params ["_name"];

        private _letters = _self get "letters";
        deleteVehicle (_letters getOrDefault ["name", []]);
        _letters set ["name", []];

        private _wall = getArray ((_self get "config") >> "nameWall");
        private _words = (toString (_self call ["codesOf", [_name]]) splitString " ") apply { toArray _x };
        if (_wall isEqualTo [] || { _words isEqualTo [] }) exitWith {};
        _wall params ["_right", "_forward", "_z", "_angle", "_room"];

        private _gap = 0.05;
        private _join = {
            private _codes = [];
            { if (_forEachIndex > 0) then { _codes pushBack 32; }; _codes append _x; } forEach _this;
            _codes
        };
        private _lines = [_words call _join];
        private _size = 0.42 min (_room / (_self call ["measure", [_lines select 0, _gap]]));
        if (_size < 0.3) then {
            // Split where the two lines come out most even.
            for "_i" from 1 to (count _words - 1) do {
                private _try = [(_words select [0, _i]) call _join, (_words select [_i, count _words]) call _join];
                private _longest = selectMax (_try apply { _self call ["measure", [_x, _gap]] });
                private _trySize = 0.36 min (_room / _longest);
                if (_trySize > _size) then { _size = _trySize; _lines = _try; };
            };
        };

        private _objects = [];
        {
            private _up = _z - _size / 2 + _size * 0.72 * ([0, 1 - 2 * _forEachIndex] select (count _lines > 1));
            _objects append (_self call ["writeLine", [_x, [_right, _forward, _up], _angle, _size, _gap]]);
        } forEach _lines;
        _letters set ["name", _objects];
    }],
    ["showNumber", compileFinal {
        params ["_number"];

        private _letters = _self get "letters";
        deleteVehicle (_letters getOrDefault ["number", []]);
        private _wall = getArray ((_self get "config") >> "numberWall");
        if (_wall isEqualTo []) exitWith { _letters set ["number", []]; };
        _wall params ["_x", "_y", "_z", "_angle", "_size"];
        _letters set ["number", _self call ["writeLine", [_self call ["codesOf", [_number]], [_x, _y, _z], _angle, _size, 0]]];
    }]
]];

GVAR(Interior)
