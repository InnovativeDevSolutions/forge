# Forge Client Mail

## Overview
The player's mailbox as an app on the tablet: inbox, sent mail, reading,
writing, replying and deleting. It is the same mailbox the phone's Mail app
shows; the server `phone` addon stores it.

## Dependencies
- `forge_client_main`
- `forge_client_common`
- `forge_client_phone` for the mail events
- `forge_client_tablet`

## Opening it
```sqf
call forge_client_mail_fnc_openUI;
```

## Main components
- `fnc_initUIBridge.sqf`: keeps a copy of the mailbox, passes it to the page,
  and counts unread mail for the badge on the tablet home screen.
- `fnc_tabletApp.sqf`: the tablet app handler.
- `fnc_handleUIEvents.sqf`: events from the page.
- `XEH_postInitClient.sqf`: listens to the phone's email events.
- `ui/src`: the page, on the shared web UI runtime like the other apps:
  `registry/store.js` holds the mailbox, `bridge.js` the events,
  `registry/events.js` the actions, `views/` draws the list, the open mail
  and the form, and `bootstrap.js` mounts them. Run `npm run build:webui`
  after changing it.

A mail's time is read from the end of its id, which the server makes from the
clock. The `timestamp` field counts from the mission start, so it is not a
date.

## UI events
| Page to game | Data | Effect |
| --- | --- | --- |
| `mail::ready` | | Page loaded; fetch the mailbox and contacts |
| `mail::send` | `{ to, subject, body }` | Send a mail; `to` is a player UID |
| `mail::read` | `{ id }` | Mark a mail read |
| `mail::delete` | `{ id }` | Delete the player's copy |
| `mail::close` | | Go back to the tablet home screen |

| Game to page | Data |
| --- | --- |
| `mail::mailbox` | `{ uid, emails }` |
| `mail::email` | A new mail, received or sent |
| `mail::read`, `mail::deleted` | `{ id }` |
| `mail::sent` | `{ success }` |
| `mail::people` | `{ uid, people }`: names for the UIDs, and who can be mailed |
