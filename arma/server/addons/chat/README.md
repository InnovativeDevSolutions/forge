# Forge Server Chat

## Overview
Holds the global chat and relays its messages. Messages live in memory only:
the newest 100 are kept, nothing is written to the database, and a mission or
server restart clears them.

## Dependencies
- `forge_server_main`
- `forge_client_chat` for response events

## Main Components
- `fnc_initChatStore.sqf`: the message store. Cleans text, limits a message to
  300 characters and a player to 5 messages per 10 seconds.

## Events
| Event | Arguments | Effect |
| --- | --- | --- |
| `forge_server_chat_requestHistory` | `[uid]` | Sends that player the stored messages |
| `forge_server_chat_requestSend` | `[uid, text, nonce]` | Stores the message and sends it to everyone |

The server finds the sender's player from the UID and takes their name from it.

| Response | Sent to | Arguments |
| --- | --- | --- |
| `forge_client_chat_responseHistory` | The player | `[messages]` |
| `forge_client_chat_receiveMessage` | Everyone | `[message]` |
| `forge_client_chat_responseSendFailed` | The sender | `[nonce, error]` |
