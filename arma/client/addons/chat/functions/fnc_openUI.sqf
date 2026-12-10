#include "..\script_component.hpp"

/*
 * File: fnc_openUI.sqf
 * Author: IDSolutions
 * Public: Yes
 *
 * Description:
 * Opens the tablet on the chat app.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * UI opened [BOOL]
 *
 * Example:
 * call forge_client_chat_fnc_openUI
 */

["chat"] call EFUNC(tablet,openUI)
