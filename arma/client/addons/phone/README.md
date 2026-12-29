# Forge Client Phone

## Overview
The phone addon provides the in-game phone UI for contacts, voice calls, SMS
messages, and email. It keeps a local `PhoneRepository` facade for view state and sends all
authoritative operations to the server phone addon.

## Dependencies
- `forge_client_main`
- server phone events from `forge_server_phone`
- notifications for contact/message/email feedback

## Main Components
- `fnc_initRepository.sqf` initializes the local phone repository.
- `fnc_handleUIEvents.sqf` translates browser events into server phone RPCs.
- `fnc_initCallService.sqf` follows the current voice call: ringing, voice,
  popup, call screen and recent calls.
- `fnc_initCallVoice.sqf` connects a call to Arma's voice chat.
- `fnc_updateCallPopup.sqf` shows the call while the phone is put away.
- `fnc_updateFocus.sqf` keeps the talk key working while the phone is open.
- `fnc_openUI.sqf` opens `RscPhone`.
- `ui/_site` contains the browser phone UI source.

## Supported Operations
- initialize and sync phone state
- refresh contacts
- add/remove contacts by UID, phone number, or email
- call, answer, decline, mute, and hang up
- send, read, and delete SMS messages
- send, read, and delete email
- push incoming message/email updates into the browser UI

## Runtime Notes
Phone data is owned by the server extension. Client state is only used to render
the phone UI and provide immediate feedback.
