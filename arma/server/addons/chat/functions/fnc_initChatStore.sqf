#include "..\script_component.hpp"

/*
 * File: fnc_initChatStore.sqf
 * Author: IDSolutions
 * Public: No
 *
 * Description:
 * Creates the global chat store (forge_server_chat_ChatStore). Messages are
 * held in memory only: the newest MAX_MESSAGES are kept, and a mission or
 * server restart clears them.
 *
 * Each message is a hashmap:
 *   id     - increasing number, unique until the restart [NUMBER]
 *   uid    - sender's UID [STRING]
 *   name   - sender's name when it was sent [STRING]
 *   text   - message text [STRING]
 *   time   - in-game time, "HH:MM" [STRING]
 *   sentAt - mission time, to group messages sent close together [NUMBER]
 *   nonce  - sending page's own id for the message [STRING]
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Chat store [HASHMAP OBJECT]
 *
 * Example:
 * call forge_server_chat_fnc_initChatStore
 */

// Messages kept in memory.
#define MAX_MESSAGES 100
// Characters in one message. Keep in step with MAX_LENGTH in the client
// addon's ui/src/data.js.
#define MAX_LENGTH 300
// Flood limit: at most RATE_LIMIT messages per player in RATE_WINDOW seconds.
#define RATE_LIMIT 5
#define RATE_WINDOW 10

#pragma hemtt ignore_variables ["_self"]
GVAR(ChatBaseStore) = compileFinal createHashMapFromArray [
    ["#type", "ChatBaseStore"],
    ["#create", compileFinal {
        _self set ["messages", []];
        _self set ["nextId", 1];
        _self set ["sendTimes", createHashMap];
        true
    }],
    ["getHistory", compileFinal {
        _self get "messages"
    }],
    // One line of printable text. Control characters become spaces so they
    // cannot break the JSON the clients hand to their chat page.
    ["cleanText", compileFinal {
        params [["_text", "", [""]]];

        private _chars = (toArray _text) apply {
            [_x, 32] select (_x < 32 || { _x in [127, 8232, 8233] })
        };

        trim toString _chars
    }],
    ["isFlooding", compileFinal {
        params [["_uid", "", [""]]];

        private _now = diag_tickTime;
        private _sendTimes = _self get "sendTimes";
        private _recent = (_sendTimes getOrDefault [_uid, []]) select { _now - _x < RATE_WINDOW };
        private _isFlooding = count _recent >= RATE_LIMIT;

        if (!_isFlooding) then { _recent pushBack _now; };
        _sendTimes set [_uid, _recent];

        _isFlooding
    }],
    // Returns [message, error]; error is "" when the message was stored.
    ["send", compileFinal {
        params [["_player", objNull, [objNull]], ["_text", "", [""]], ["_nonce", "", [""]]];

        private _uid = getPlayerUID _player;
        if (_uid isEqualTo "") exitWith { [createHashMap, "Only players can send messages."] };

        private _clean = _self call ["cleanText", [_text]];
        if (_clean isEqualTo "") exitWith { [createHashMap, "Type a message first."] };

        if (count toArray _clean > MAX_LENGTH) exitWith {
            [createHashMap, format ["Messages can be up to %1 characters.", MAX_LENGTH]]
        };

        if (_self call ["isFlooding", [_uid]]) exitWith {
            [createHashMap, "You're sending messages too quickly. Wait a few seconds."]
        };

        private _id = _self get "nextId";
        _self set ["nextId", _id + 1];

        private _message = createHashMapFromArray [
            ["id", _id],
            ["uid", _uid],
            ["name", name _player],
            ["text", _clean],
            ["time", [dayTime, "HH:MM"] call BFUNC(timeToString)],
            ["sentAt", time],
            ["nonce", _nonce]
        ];

        private _messages = _self get "messages";
        _messages pushBack _message;
        if (count _messages > MAX_MESSAGES) then { _messages deleteAt 0; };

        [_message, ""]
    }]
];

GVAR(ChatStore) = createHashMapObject [GVAR(ChatBaseStore), []];
GVAR(ChatStore)
