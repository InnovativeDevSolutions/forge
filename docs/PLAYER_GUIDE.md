# Player Guide

Use this guide as the player-facing overview for Forge systems. It explains
what players interact with during normal missions, how task assignment works,
and what persistent storage limits apply.

## Opening Forge Interactions

Most Forge actions are opened from the interaction menu, a radial menu around
the middle of the screen. Tablet and Phone are always on it; standing near a
configured mission object adds more choices.

![Custom interaction menu](images/player/interaction_menu.jpg)

Press `Tab` by default to open the interaction menu, and `Tab` or `Esc` to close
it. Server settings or local keybind changes may use a different key.

Point at a choice and click, or press its number. In a submenu, `Backspace` goes
back.

Players usually need to be within 5 meters of an interaction object such as a
bank terminal, ATM, store counter, garage terminal, or locker.

## Tablet

The tablet holds the Dispatch (CAD), Organization, Chat, Mail and Bank apps.
Open the interaction menu and choose Tablet, then click an app.

![Tablet home screen](images/player/tablet_home.jpg)

Click F1 on the tablet's bottom edge to return to the home screen, or the power
button to close the tablet.

## CAD and Tasks

CAD is the main task and dispatch system. It is used for mission contracts,
group status, support requests, dispatch orders, and task assignment.

![CAD operations task board](images/player/cad_ops_board.jpg)

Player workflow:

1. Open the interaction menu, choose Tablet, then open Dispatch.
2. Review available or assigned tasks.
3. If a dispatcher assigns a task to your group, the group leader must
   accept or decline it.
4. If no dispatcher is online, CAD shows every available contract under "No
   dispatcher on duty" and the group leader can **Claim** one for the group.
   A claim is accepted at once. A group holds one contract at a time, and
   claiming stops as soon as a dispatcher joins.
5. Once accepted, the task becomes active for the assigned group.
6. Complete the task objective shown by CAD, map task state, and mission
   instructions.

Map focus behavior:

- Click an assigned or accepted task in the operations task board to center the
  map on that task.
- Click a roster member to center the map on that player.
- Click a support request to center the map on the request location.
- Dispatch map mode supports the same focus behavior for groups, contracts,
  and support requests.

Dispatch workflow:

![CAD dispatch overview](images/player/cad_dispatch_board.jpg)

1. Open CAD with a dispatcher-enabled slot or permission.
2. Use dispatch mode. The Overview tab lists what needs attention: groups in
   danger, support requests, and contracts without a group.
3. Assign available contracts to active groups in the Contracts tab. The group
   list shows each group's status. A group is greyed out when its organization's
   reputation or standing is too low for the contract.
4. Send dispatch orders or close completed orders as needed (requires the dispatch addon).
5. Track group status in the Groups tab and recent CAD activity in Overview.

![CAD dispatch contracts](images/player/cad_dispatch_contracts.jpg)

Dispatch access:

- The CEO slot can administer the default organization and use CAD dispatch
  permissions.
- The Dispatch slot grants CAD dispatch permissions without default
  organization administration rights.
- Players who are the CEO or owner of their own organization also receive CAD
  dispatch permissions.

Important task behavior:

- CAD assignment reserves a task for a group.
- The task starts after the assigned group leader accepts it.
- If the leader declines, the task returns to the open contract board.
- Some task timers wait for group-leader acceptance before counting down.

## Chat

Chat is a global conversation with everyone on the server.

![Global chat](images/player/chat.jpg)

1. Open the interaction menu, choose Tablet, then open Chat.
2. Type a message and press Enter or click the send button.

The Chat tile shows how many messages you have not seen. The last 100 messages
are kept until the server restarts.

## Mail

Mail is your mailbox on the tablet, the same one as in the phone's Mail app.

1. Open the interaction menu, choose Tablet, then open Mail.
2. Click a mail to read it, or New mail to write one. You can mail anyone
   online and anyone in your phone contacts.

Organization invites, payroll, payments, credit lines, credit line repayments and contract offers are
also mailed to you. You cannot reply to those. The Mail tile shows how many
mails you have not read.

## Phone

The phone provides contacts, voice calls, messages, email, mobile bank access, and local
utility apps.

![Phone home screen](images/player/phone_home.jpg)

### Contacts

Use Contacts to keep track of other players by phone number or email address.
Adding contacts makes it easier to start messages and emails without manually
entering recipient details every time.

![Phone contacts screen](images/player/phone_contacts.jpg)

### Calls

Open the Phone app to dial a number on the keypad, or choose a contact and
select Call. Recents lists your last 50 calls; select one to call back. You can
only call players who are on the server.

When someone calls you, the phone rings and their name appears at the top of
the screen, even with the phone put away:

| Key | Action |
| --- | --- |
| Shift + P | Answer |
| Ctrl + P | Hang up, or decline a call that is ringing |
| Alt + P | Mute or unmute your microphone |

Change these under Controls > Addon Controls. The buttons on the phone do the
same.

Talk with your normal push-to-talk key, with the phone open or put away. It
does not work while you type in a text field on the phone. Answering switches your voice chat to
the call, and hanging up switches it back. If you change voice channel during a
call, the other player stops hearing you until you change back to Phone call. A
call ends if either player dies, and rings for 30 seconds before giving up.

### Messages

Messages are short player-to-player conversations. Use Messages to start or
continue a conversation with a contact, read incoming messages, mark messages as
read, or delete messages you no longer need.

![Phone messages screen](images/player/phone_messages.jpg)

![Example phone message conversation](images/player/phone_message_example.jpg)

### Email

Email is used for longer player-to-player communication. Use Email to send a
subject and body to another player, read incoming mail, mark email as read, or
delete old email.

![Phone email screen](images/player/phone_email.jpg)

![Example phone email](images/player/phone_email_example.jpg)

### Wallet

Wallet is the phone version of the bank app. Use it to refresh your account
view, check your available balance, review cash and pending earnings, deposit all
pending earnings, and pay your organization credit line when payment is due.

![Phone wallet app](images/player/phone_wallet.jpg)

Deposit Earnings deposits the full pending earnings amount. Players do not enter
a custom amount for that action.

### Local Phone Apps

Notes, calendar events, clocks, alarms, and theme preferences are local utility
features. They are saved for the local player profile and should not be treated
as shared multiplayer data.

## Bank and ATM

Bank and ATM access are separate.

Use a bank object for full banking:

![Bank app](images/player/bank_app.jpg)

- view account information
- transfer funds
- deposit earnings
- change PIN

Use an ATM for limited account access:

![ATM PIN screen](images/player/atm_app_pin.jpg)

![ATM home screen](images/player/atm_app_home.jpg)

- PIN-gated account actions
- ATM banking workflows
- no PIN changes

If a PIN prompt appears, enter the correct PIN before attempting account
actions.

## Organizations

Players start in the default organization. A player can create a player-owned
organization only if they have `$50,000` available for the registration fee.
Organization access depends on the player's role. Open it from the tablet's
Organization app.

![Organization home screen](images/player/org_home.jpg)

![Organization registration screen](images/player/org_registration.jpg)

The Organization app has five tabs:

- Overview: funds, reputation, activity, and standing with each faction.

![Organization dashboard](images/player/org_dashboard.jpg)

- Members: the roster, invitations, and each member's credit.

![Organization members](images/player/org_members.jpg)

- Fleet and assets: vehicles and supplies the organization owns.

![Organization fleet and assets](images/player/org_fleet.jpg)

- Treasury: payroll, payments to members, and credit lines.

![Organization treasury screen](images/player/org_treasury.jpg)

- Settings: organization details, and registering your own organization.

![Organization settings](images/player/org_settings.jpg)

Default organization:

- The `ceo` slot can administer the default organization.
- The `dispatch` slot receives CAD dispatch permissions, but does not receive
  default organization administration rights.

Player-owned organizations:

- The player who created the organization is its owner or CEO. The owner is not
  counted as a member, but is paid by payroll and can have a credit line.
- The owner can administer the organization, including treasury and roster
  actions exposed by the organization interface.
- Organization owners can invite players, manage members, assign credit lines,
  transfer funds or run payroll when funds are available, and disband the
  organization.
- Organization owners can use organization funds for supported store purchases.
- Members may receive assigned credit lines, accept or decline organization
  invites, and leave the organization.
- The organization CEO or owner cannot leave their own organization directly.
  They must disband the organization if they want to leave it.

Organization actions are server-authoritative. If an organization action fails,
check that the player has the correct role, the player or organization has
enough funds, and the target player is eligible for the action.

## Store

Stores sell unlocks and equipment through the configured server-side catalog.

![Store catalog](images/player/store_catalog.jpg)

To find something, pick a department from the strip or the picture tiles, or
search from any page. A search covers every department unless you have one
open. The sidebar narrows the results by department, item type and what your
balance covers, and the menu above the items changes the sort order.

Weapons and Vehicles open a second set of tiles, one for each slot or class.

![Store vehicle classes](images/player/store_vehicles.jpg)

Open the cart from the top right to change quantities, choose how to pay and
check out. It shows the balance you will have left, or how much you are short.

Store purchases may grant:

- items or equipment added to the locker
- matching gear unlocks in the virtual arsenal
- vehicle unlocks in the virtual garage
- other mission-configured rewards

Store purchases are server-authoritative. If a purchase succeeds, the relevant
bank, locker, virtual arsenal, virtual garage, or organization state updates
from the server.

![Store cart and checkout](images/player/store_checkout.jpg)

Vehicle purchases unlock the vehicle in the virtual garage. They do not place a
physical vehicle into the player's 5-slot garage. Use the virtual garage to
spawn an unlocked vehicle, and use the garage to store or retrieve live world
vehicles.

## Transport

Transport points let players pay to travel between configured mission locations.
They may represent ferries, terminals, air shuttles, or other mission-specific
travel points.

![Actor menu Transport action](images/player/transport_menu_action.jpg)

Player workflow:

1. Stand near a transport point.
2. Open the actor interaction menu.
3. Select Transport.
4. Select a destination from the transport submenu, or click the middle or press
   `Backspace` to go back.

![Transport destination submenu](images/player/transport_destination_menu.jpg)

The destination price is based on distance. The server charges player bank
first, player cash second, then organization credit line fallback when
available. If payment succeeds, the player is moved to the selected arrival
point. Nearby eligible vehicles or passengers may be moved with the player when
the mission has configured the transport point for cargo movement.

![Transport completion notification](images/player/transport_complete.jpg)

## Locker and Virtual Arsenal

The locker is personal item storage.

![Locker storage](images/player/locker.jpg)

Locker rules:

- Up to 25 items can be stored.
- The locker saves when the locker container is closed.
- Over-capacity storage can warn or fail depending on server handling.
- Multiple locker access points on the map open local copies of the locker
  object, but all of them use the same personal locker inventory.
- Store purchases merge granted items into the same personal locker by
  classname; extra locker objects on the map do not duplicate store grants.

The virtual arsenal is locked down. Players only see gear they have been
granted or have unlocked through systems such as the store. The virtual arsenal
is not intended to expose the full unrestricted Arma arsenal.

![Virtual arsenal unlocks](images/player/virtual_arsenal.jpg)

## Garage and Virtual Garage

The garage stores physical player vehicles that have been saved from the world.

To store a vehicle, park it by the garage and get out. Open the garage, select
the vehicle under Nearby, and choose Store vehicle. The same panel can refuel,
repair and rearm it, billed to your organization.

![Garage with a nearby vehicle](images/player/garage.jpg)

To get a vehicle back, select it under Stored and choose Retrieve vehicle. If
the spawn lane is blocked, move whatever is parked there and refresh.

![Garage with a stored vehicle](images/player/garage_stored.jpg)

Garage rules:

- Up to 5 vehicles can be stored.
- Stored vehicles can be retrieved from a garage interaction point.
- Retrieved vehicles become live world vehicles again.
- Vehicle service actions operate on live nearby vehicles, not vehicles that
  are still stored.

The virtual garage is locked down. Players only see vehicles they have been
granted or have unlocked through systems such as the store. Virtual garage
unlocks are separate from the 5 physical vehicle slots in the garage. The
virtual garage uses mission-configured spawn lanes, and spawning may be blocked
if the spawn position is occupied.

![Virtual garage unlocks](images/player/virtual_garage.jpg)

## Economy Services

Economy services are server-controlled. Charges must succeed before the world
effect is applied.

![Garage service controls](images/player/garage.jpg)

### Medical

Medical services are player-funded first.

![Medical respawn screen](images/player/medical_respawn.jpg)

Billing order:

1. Player bank balance.
2. Player cash.
3. Organization funds, when allowed by the server.
4. Organization credit-line debt for the player when organization fallback is
   used.

Medical respawn placement uses mission-configured medical spawn objects.

### Refuel

Refuel service is organization-funded. If the organization cannot cover the
cost, the vehicle is not refueled or the fuel level is rolled back.

Refuel is available from the garage app dashboard shown above.

### Repair

Repair service is organization-funded. The repair is only applied after the
organization charge succeeds.

Repair is available from the garage app dashboard shown above.

### Rearm

If the mission exposes rearm service through the economy or support workflow,
expect it to follow the same server-authoritative pattern: the service request
must be accepted and billed before equipment or vehicle state changes are
applied.

Rearm is available from the garage app dashboard shown above.

## Common Player Checks

If a system does not appear or does not work:

- Move closer to the interaction object.
- Confirm you are using the correct object type, such as ATM vs bank.
- Confirm your group leader has accepted an assigned CAD task.
- Confirm the needed store unlock has been purchased before checking VA or VG.
- Confirm the garage spawn point is clear before using the virtual garage.
- Confirm your player, cash, bank, or organization funds can cover the service.

## Related Guides

- [Mission Designer Guide](./MISSION_DESIGNER_GUIDE.md)
- [Client CAD Usage Guide](./CLIENT_CAD_USAGE_GUIDE.md)
- [Client Phone Usage Guide](./CLIENT_PHONE_USAGE_GUIDE.md)
- [Client Bank Usage Guide](./CLIENT_BANK_USAGE_GUIDE.md)
- [Client Garage Usage Guide](./CLIENT_GARAGE_USAGE_GUIDE.md)
- [Client Locker Usage Guide](./CLIENT_LOCKER_USAGE_GUIDE.md)
- [Organization Usage Guide](./ORG_USAGE_GUIDE.md)
- [Store Usage Guide](./STORE_USAGE_GUIDE.md)
- [Economy Usage Guide](./ECONOMY_USAGE_GUIDE.md)
