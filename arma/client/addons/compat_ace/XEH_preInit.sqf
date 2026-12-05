#include "script_component.hpp"

// Runs after the actor and locker preInit (they are required addons), so
// these replace the vanilla providers those addons define.

#pragma hemtt ignore_variables ["_self"]
EGVAR(locker,ArsenalProvider) = createHashMapObject [[
    ["#type", "AceArsenalProvider"],
    ["addVirtualCargo", compileFinal {
        params [["_box", objNull, [objNull]], ["_category", "", [""]], ["_classes", [], [[]]]];

        if (isNull _box || { _classes isEqualTo [] }) exitWith { false };

        // ACE sorts items, weapons, magazines and backpacks itself.
        [_box, _classes, false] call AFUNC(arsenal,addVirtualItems);
        true
    }],
    ["open", compileFinal {
        params [["_box", objNull, [objNull]], ["_unit", objNull, [objNull]]];

        if (isNull _box || { isNull _unit }) exitWith { false };

        [_box, _unit, false] call AFUNC(arsenal,openBox);
        true
    }]
]];

EGVAR(actor,WeaponProvider) = createHashMapObject [[
    ["#type", "AceWeaponProvider"],
    ["holster", compileFinal {
        params [["_unit", objNull, [objNull]]];

        if (isNull _unit) exitWith { false };

        [_unit] call AFUNC(weaponselect,putWeaponAway);
        true
    }]
]];

// Fuel billing: ACE refuel reports each refuel to the server economy.
["ace_refuel_started", {
    params ["_source", "_target", "", "_unit"];
    [SRPC(economy,FuelStart), [_source, _target, _unit]] call CFUNC(serverEvent);
}] call CFUNC(addEventHandler);

["ace_refuel_tick", {
    params ["_source", "_target", "_amount"];
    [SRPC(economy,FuelTick), [_source, _target, _amount]] call CFUNC(serverEvent);
}] call CFUNC(addEventHandler);

["ace_refuel_stopped", {
    params ["_source", "_target"];
    [SRPC(economy,FuelStop), [_source, _target]] call CFUNC(serverEvent);
}] call CFUNC(addEventHandler);
