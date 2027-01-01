#include "..\script_component.hpp"

/*
 * File: fnc_initAmbience.sqf
 * Author: IDSolutions
 * Date: 2027-01-01
 * Public: No
 *
 * Description:
 * Initializes the ambience of an office while the player is inside: lamps,
 * the building's own sounds, how bright the picture is, and the washroom
 * mirror. Runs on this computer only.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Ambience [HASHMAP OBJECT]
 *
 * Example:
 * call forge_client_headquarters_fnc_initAmbience
 */

#define LAMP_BRIGHTNESS 85
// Outdoor sounds (wind, sea, birds) inside, 0 to 1.
#define OUTDOOR_VOLUME 0.1
// The darkest the picture is set for, so that rooms are not washed out.
#define MIN_APERTURE 5.5
#define PIP_NAME "forgehqmirror"

#pragma hemtt ignore_variables ["_self"]
GVAR(Ambience) = createHashMapObject [[
    ["#type", "Ambience"],
    ["#create", compileFinal { _self call ["reset", []]; }],
    ["reset", compileFinal {
        _self set ["lamps", createHashMap]; // level -> lights
        _self set ["level", 0]; // the level that is lit
        _self set ["sounds", []]; // [file, place, pitch, distance, zones, room, ID of the playing sound]
        _self set ["aperture", -1]; // -1: the game decides
        _self set ["isQuiet", false];
        _self set ["mirror", createHashMap];
    }],

    ["isInBox", compileFinal {
        params ["_position", "_box"];
        _position params ["_x", "_y", "_z"];
        _box params ["_x0", "_x1", "_y0", "_y1", "_z0", "_z1"];
        _x > _x0 && { _x < _x1 } && { _y > _y0 } && { _y < _y1 } && { _z > _z0 } && { _z < _z1 }
    }],
    ["start", compileFinal {
        // For the office that Interior has just built.
        _self call ["stop", []];
        private _config = GVAR(Interior) get "config";

        {
            private _lights = (getArray _x) apply {
                _x params ["_right", "_forward", "_up", ["_color", [1, 0.96, 0.88]]];
                private _light = "#lightpoint" createVehicleLocal [0, 0, 0];
                _light setPosASL (GVAR(Interior) call ["toWorld", [[_right, _forward, _up]]]);
                _light setLightColor _color;
                _light setLightAmbient (_color vectorMultiply 0.75);
                _light setLightIntensity 0;
                _light setLightDayLight false;
                _light setLightAttenuation [1.2, 1, 0, 1.2, 2, 9];
                _light
            };
            (_self get "lamps") set [parseNumber ((configName _x) select [6]), _lights];
        } forEach configProperties [_config >> "Lights", "isArray _x"];

        private _sounds = _self get "sounds";
        {
            private _sound = _x;
            {
                // Slightly different pitches, so copies don't sound like one.
                _sounds pushBack [
                    getText (_sound >> "file"),
                    GVAR(Interior) call ["toWorld", [_x]],
                    1 + 0.04 * (_forEachIndex % 3),
                    getNumber (_sound >> "distance"),
                    getArray (_sound >> "zones"),
                    getText (_sound >> "room"),
                    -1
                ];
            } forEach getArray (_sound >> "places");
        } forEach ("true" configClasses (_config >> "Sounds"));

        private _mirror = _config >> "Mirror";
        private _glass = (GVAR(Interior) call ["findObjects", ["base", getText (_mirror >> "item")]]) param [0, objNull];
        if (isClass _mirror && { !isNull _glass }) then {
            getArray (_mirror >> "place") params ["_right", "_forward", "_up", "_angle"];
            _self set ["mirror", createHashMapFromArray [
                ["object", _glass],
                ["middle", GVAR(Interior) call ["toWorld", [[_right, _forward, _up]]]],
                ["out", GVAR(Interior) call ["toDirection", [_angle]]],
                ["side", GVAR(Interior) call ["toDirection", [_angle - 90]]],
                ["material", getText (_mirror >> "material")],
                ["camera", objNull],
                ["next", 0]
            ]];
        };
    }],
    ["stop", compileFinal {
        { deleteVehicle _y; } forEach (_self get "lamps");
        _self call ["playSounds", ["", false]];
        _self call ["setExposure", [false]];
        _self call ["stopMirror", []];
        _self call ["reset", []];
    }],
    ["tick", compileFinal {
        // A few times a second. Follows the view, not the player, so that
        // spectators and cameras hear and see the right thing.
        private _view = AGLToASL positionCameraToWorld [0, 0, 0];
        private _place = GVAR(Interior) call ["toOffice", [_view]];
        private _zones = "true" configClasses ((GVAR(Interior) get "config") >> "Zones");
        private _index = _zones findIf {
            _self call ["isInBox", [_place, getArray (_x >> "box")]]
            && { GVAR(Interior) call ["owns", [getText (_x >> "room")]] }
        };
        private _isInside = _index >= 0;
        private _zone = [configNull, _zones param [_index, configNull]] select _isInside;

        _self call ["light", [getNumber (_zone >> "level")]];
        _self call ["playSounds", [["", configName _zone] select _isInside, _isInside]];
        _self call ["setExposure", [_isInside]];
    }],
    ["light", compileFinal {
        // Arma's lamps shine through floors, so only one level is lit.
        params ["_level"];

        private _lamps = _self get "lamps";
        if (_level isNotEqualTo (_self get "level")) then {
            _self set ["level", _level];
            {
                private _brightness = [0, LAMP_BRIGHTNESS] select (_x isEqualTo _level);
                { _x setLightIntensity _brightness; } forEach _y;
            } forEach _lamps;
        };
        if (_level isNotEqualTo 1) exitWith {};

        private _dimmed = LAMP_BRIGHTNESS - 15 * (GVAR(Interior) call ["blindsDown", []]);
        private _lights = _lamps getOrDefault [1, []];
        {
            (_lights param [_x, objNull]) setLightIntensity _dimmed;
        } forEach getArray ((GVAR(Interior) get "config") >> "Blinds" >> "lamps");
    }],
    ["playSounds", compileFinal {
        params ["_zone", "_isInside"];

        if (_isInside isNotEqualTo (_self get "isQuiet")) then {
            _self set ["isQuiet", _isInside];
            if (_isInside) then { _self set ["outdoorVolume", environmentVolume]; };
            1.5 fadeEnvironment ([_self getOrDefault ["outdoorVolume", 1], OUTDOOR_VOLUME] select _isInside);
        };
        {
            _x params ["_file", "_place", "_pitch", "_distance", "_zones", "_room", "_id"];
            private _isOn = _isInside && { _zone in _zones } && { GVAR(Interior) call ["owns", [_room]] };
            if (_isOn && { _id < 0 }) then {
                _x set [6, playSound3D [_file, objNull, false, _place, 1, _pitch, _distance, 0, true, true]];
            };
            if (!_isOn && { _id >= 0 }) then {
                stopSound _id;
                _x set [6, -1];
            };
        } forEach (_self get "sounds");
    }],
    ["setExposure", compileFinal {
        // The game opens the "eyes" too far in these rooms. This follows its
        // own estimate for daylight, with a lower limit for the lamps.
        params ["_isInside"];

        private _aperture = _self get "aperture";
        if (!_isInside) exitWith {
            if (_aperture >= 0) then {
                _self set ["aperture", -1];
                setApertureNew [-1];
            };
        };

        private _now = apertureParams;
        private _goal = MIN_APERTURE max (0.95 * (_now select 2));
        if (GVAR(Interior) call ["isAtBlinds", []]) then {
            _goal = _goal * (1 + 0.3 * sunOrMoon * (GVAR(Interior) call ["blindsDown", []]));
        };
        // Fades over about a second, but not on arrival: the screen is black.
        _aperture = [_aperture + (_goal - _aperture) * 0.35, _goal] select (_aperture < 0);
        _self set ["aperture", _aperture];
        setApertureNew [_aperture, _aperture, _aperture, 1];
    }],

    // --- Mirror ------------------------------------------------------------

    ["updateMirror", compileFinal {
        // Every frame. A camera on the glass looks where the line of sight
        // bounces to. Starting one ends any other scripted camera, so it only
        // runs while the player looks with their own eyes, near the mirror.
        private _mirror = _self get "mirror";
        if (_mirror isEqualTo createHashMap) exitWith {};

        private _middle = _mirror get "middle";
        private _out = _mirror get "out";
        private _line = _middle vectorDiff AGLToASL positionCameraToWorld [0, 0, 0];
        private _depth = -(_line vectorDotProduct _out);
        private _isNear = isPiPEnabled
            && { _depth > 0.05 } && { _depth < 4.3 }
            && { abs (_line select 2) < 1.4 }
            && { abs ((_line vectorDotProduct (_mirror get "side")) - 0.85) < 1.85 }
            && { vectorMagnitude (_line vectorAdd (eyePos player vectorDiff _middle)) < 5 };
        if (!_isNear) exitWith { _self call ["stopMirror", []]; };

        private _camera = _mirror get "camera";
        if (isNull _camera) then {
            _camera = "camera" camCreate [0, 0, 0];
            _mirror set ["camera", _camera];
            _mirror set ["next", 0];
            private _object = _mirror get "object";
            _object setObjectTexture [0, format ["#(argb,1024,1024,1)r2t(%1,1.94)", PIP_NAME]];
            _object setObjectMaterial [0, _mirror get "material"];
        };
        // Another camera (Zeus, arsenal) can switch the picture off.
        if (diag_tickTime > (_mirror get "next")) then {
            _mirror set ["next", diag_tickTime + 1];
            _camera cameraEffect ["internal", "back", PIP_NAME];
        };
        _camera setPosASL _middle;
        _camera setVectorDirAndUp [vectorNormalized (_line vectorAdd (_out vectorMultiply (2 * _depth))), [0, 0, 1]];
        _camera camSetFov ((0.8 / vectorMagnitude _line) min 1.1 max 0.3);
        _camera camCommit 0;
    }],
    ["stopMirror", compileFinal {
        private _mirror = _self get "mirror";
        private _camera = _mirror getOrDefault ["camera", objNull];
        if (isNull _camera) exitWith {};

        _camera cameraEffect ["terminate", "back", PIP_NAME];
        camDestroy _camera;
        _mirror set ["camera", objNull];
        private _object = _mirror get "object";
        private _config = configOf _object;
        _object setObjectTexture [0, (getArray (_config >> "hiddenSelectionsTextures")) select 0];
        _object setObjectMaterial [0, (getArray (_config >> "hiddenSelectionsMaterials")) select 0];
    }]
]];

GVAR(Ambience)
