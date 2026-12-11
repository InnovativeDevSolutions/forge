#include "script_component.hpp"

// Not in the main menu background scene: no server to load from there.
if !(IN_MISSION) exitWith {};

if (isNil QGVAR(MailUIBridge)) then { call FUNC(initUIBridge); true };

// The mailbox belongs to the phone; these are the phone's own events, so both
// always show the same mail.
[QEGVAR(phone,updateEmails), {
    params [["_emails", [], [[]]]];
    GVAR(MailUIBridge) call ["handleEmails", [_emails]];
}] call CFUNC(addEventHandler);

{
    [_x, {
        params [["_email", createHashMap, [createHashMap]]];
        GVAR(MailUIBridge) call ["handleEmail", [_email]];
    }] call CFUNC(addEventHandler);
} forEach [QEGVAR(phone,updateEmailSent), QEGVAR(phone,updateEmailReceived)];

[QEGVAR(phone,updateEmailRead), {
    params [["_id", "", [""]]];
    GVAR(MailUIBridge) call ["handleRead", [_id]];
}] call CFUNC(addEventHandler);

[QEGVAR(phone,updateEmailDeleted), {
    params [["_id", "", [""]]];
    GVAR(MailUIBridge) call ["handleDeleted", [_id]];
}] call CFUNC(addEventHandler);

[QEGVAR(phone,responseSendEmail), {
    params [["_success", false, [false]]];
    GVAR(MailUIBridge) call ["sendToPage", ["mail::sent", createHashMapFromArray [["success", _success]]]];
}] call CFUNC(addEventHandler);

[QEGVAR(phone,responsePlayerNames), {
    params [["_names", createHashMap, [createHashMap]]];
    GVAR(MailUIBridge) call ["handleNames", [_names]];
}] call CFUNC(addEventHandler);

// The phone asks for its contacts once the player has loaded, so the first
// answer is also the time to fetch the mail for the badge.
[QEGVAR(phone,updateContacts), {
    params [["_contacts", [], [[]]]];
    GVAR(MailUIBridge) call ["handleContacts", [_contacts]];
}] call CFUNC(addEventHandler);
