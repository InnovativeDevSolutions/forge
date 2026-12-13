# Forge Client Chat

## Overview
Global chat for everyone on the server, as an app on the tablet. The server
holds the messages in memory (see the server `chat` addon); nothing is saved.

## Dependencies
- `forge_client_main`
- `forge_client_common`
- `forge_client_tablet`
- `forge_server_chat` for the messages

## Opening it
```sqf
call forge_client_chat_fnc_openUI;
```

## Main components
- `fnc_initUIBridge.sqf`: passes messages between the page and the server, and
  counts unread messages for the badge on the tablet home screen.
- `fnc_tabletApp.sqf`: the tablet app handler.
- `fnc_handleUIEvents.sqf`: events from the page.
- `ui/src`: the page, on the shared web UI runtime like the other apps:
  `registry/store.js` holds the messages and players, `bridge.js` the
  events, `registry/events.js` the actions, `views/` draws the side list and
  messages, and `bootstrap.js` mounts them. Run `npm run build:webui`
  after changing it.

## UI events
| Page to game | Data | Effect |
| --- | --- | --- |
| `chat::ready` | | Page loaded; fetch the history and players |
| `chat::send` | `{ text, nonce }` | Send a message |
| `chat::players` | | Refresh the online list |
| `chat::close` | | Go back to the tablet home screen |

| Game to page | Data |
| --- | --- |
| `chat::history` | `{ uid, messages }` |
| `chat::message` | A message: `{ id, uid, name, text, time, sentAt, nonce }` |
| `chat::send::failure` | `{ nonce, message }` |
| `chat::players` | `{ uid, players }` |
