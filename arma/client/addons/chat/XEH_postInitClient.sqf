#include "script_component.hpp"

// Not in the main menu background scene: no server to load from there.
if !(IN_MISSION) exitWith {};

if (isNil QGVAR(ChatUIBridge)) then { call FUNC(initUIBridge); true };

[QGVAR(responseHistory), {
    params [["_messages", [], [[]]]];

    GVAR(ChatUIBridge) call ["handleHistory", [_messages]];
}] call CFUNC(addEventHandler);

[QGVAR(receiveMessage), {
    params [["_message", createHashMap, [createHashMap]]];

    GVAR(ChatUIBridge) call ["handleMessage", [_message]];
}] call CFUNC(addEventHandler);

[QGVAR(responseSendFailed), {
    params [["_nonce", "", [""]], ["_error", "", [""]]];

    GVAR(ChatUIBridge) call ["handleSendFailed", [_nonce, _error]];
}] call CFUNC(addEventHandler);
