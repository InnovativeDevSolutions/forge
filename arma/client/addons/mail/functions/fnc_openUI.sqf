#include "..\script_component.hpp"

/*
 * File: fnc_openUI.sqf
 * Author: IDSolutions
 * Public: Yes
 *
 * Description:
 * Opens the tablet on the mail app.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * UI opened [BOOL]
 *
 * Example:
 * call forge_client_mail_fnc_openUI
 */

["mail"] call EFUNC(tablet,openUI)
