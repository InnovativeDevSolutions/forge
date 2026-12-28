#include "..\script_component.hpp"

/*
 * Author: IDSolutions
 * Lets the talk key work while the phone is open during a call. The phone's
 * page takes every key while it has the keyboard, push to talk included, so
 * the keyboard is moved to an invisible button, which leaves the game its
 * keys. The page keeps it while the player types in a text field, and gets
 * it back after the call. The mouse works either way.
 *
 * Clicking the page gives it the keyboard again, so the call service runs
 * this all through a call.
 *
 * Arguments:
 * 0: A call is connected <BOOL>
 *
 * Return Value:
 * None
 *
 * Example:
 * [true] call forge_client_phone_fnc_updateFocus
 *
 * Public: No
 */

params [["_isInCall", false, [false]]];

private _display = uiNamespace getVariable ["RscPhone", displayNull];
if (isNull _display) exitWith {};

private _page = _display displayCtrl 1001;
private _holder = _display displayCtrl 1002;
private _wanted = [_page, _holder] select (_isInCall && { !(missionNamespace getVariable [QGVAR(isTyping), false]) });

if (!isNull _wanted && { focusedCtrl _display isNotEqualTo _wanted }) then { ctrlSetFocus _wanted; };
