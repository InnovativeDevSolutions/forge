#include "script_component.hpp"

// Only the server runs the server mod, also when a player who joins has it loaded.
if (!isServer) exitWith {};

PREP_RECOMPILE_START;
#include "XEH_PREP.hpp"
PREP_RECOMPILE_END;

if (isNil QGVAR(ChatStore)) then { call FUNC(initChatStore); true };

// A client opened the chat: send it the messages held in memory.
[QGVAR(requestHistory), {
    params [["_uid", "", [""]]];

    private _player = [_uid] call EFUNC(common,getPlayer);
    if (isNull _player) exitWith { ["WARNING", format ["Chat history requested for unknown player %1.", _uid]] call EFUNC(common,log); };

    [CRPC(chat,responseHistory), [GVAR(ChatStore) call ["getHistory", []]], _player] call CFUNC(targetEvent);
}] call CFUNC(addEventHandler);

// The sender's name comes from their player object, never from the message. _nonce is the sending page's own id for the message: it comes back
// so that page can match the reply to the bubble it is already showing.
[QGVAR(requestSend), {
    params [["_uid", "", [""]], ["_text", "", [""]], ["_nonce", "", [""]]];

    private _player = [_uid] call EFUNC(common,getPlayer);
    if (isNull _player) exitWith { ["WARNING", format ["Chat message from unknown player %1.", _uid]] call EFUNC(common,log); };

    private _result = GVAR(ChatStore) call ["send", [_player, _text, _nonce select [0, 64]]];
    _result params ["_message", "_error"];

    if (_error isNotEqualTo "") exitWith {
        [CRPC(chat,responseSendFailed), [_nonce, _error], _player] call CFUNC(targetEvent);
    };

    [CRPC(chat,receiveMessage), [_message]] call CFUNC(globalEvent);
}] call CFUNC(addEventHandler);
