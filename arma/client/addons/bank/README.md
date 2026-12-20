# Forge Client Bank

## Overview
The bank addon provides the client banking UI and browser bridge for account
hydrate, deposits, withdrawals, transfers, PIN entry, earnings deposits, and
credit-line repayment. It also exposes PIN changes from the full bank UI.

The same page runs in three modes: **bank** (the bank building), **ATM**, and
**online** banking, the tablet's Bank app. Online banking has transfers,
credit-line repayment, earnings deposits and PIN changes, but no cash deposit
or withdrawal: those need a bank or an ATM. The server only knows bank and
ATM sessions; online banking asks it for a bank session, and the bridge marks
the payload `session.online` so the page leaves the cash card out.

## Dependencies
- `forge_client_common`
- `forge_client_main`
- `forge_client_tablet` (the Bank tablet app)
- server bank events from `forge_server_bank`
- notifications for server-driven messages

## Main Components
- `fnc_initRepository.sqf` tracks account load state.
- `fnc_initUIBridge.sqf` translates browser requests into server RPCs and sends
  server responses back to the browser.
- `fnc_handleUIEvents.sqf` handles `bank::*` browser events.
- `fnc_openUI.sqf` opens `RscBank`; ATM mode is supported by passing `true`.
- `fnc_tabletApp.sqf` and `ui/TabletApp.hpp`: the Bank tablet app (idc 1501).
  Its close button goes back to the tablet's home screen.

## Browser Events
- `bank::ready`
- `bank::refresh`
- `bank::deposit::request`
- `bank::withdraw::request`
- `bank::transfer::request`
- `bank::depositEarnings::request`
- `bank::repayCreditLine::request`
- `bank::pin::request`
- `bank::pin::change::request`
- `bank::close`

## Runtime Notes
The client only displays and requests account changes. The server bank addon and
extension own validation, balances, authorization, and persistence.
