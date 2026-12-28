#include "\forge\forge_client\addons\main\data\hpp\defineDIKCodes.hpp"

[
    _category, QGVAR(ForgePhone),
    [LSTRING(phone), LSTRING(phoneTooltip)], {
        [] call FUNC(openUI)
    }, {}, [DIK_P, [false, false, false]]
] call CFUNC(addKeybind);

// These work with the phone put away, and only do anything during a call.
[
    _category, QGVAR(AnswerCall),
    [LSTRING(answerCall), LSTRING(answerCallTooltip)], {
        if (isNil QGVAR(CallService)) exitWith { false };
        GVAR(CallService) call ["answer", []]
    }, {}, [DIK_P, [true, false, false]]
] call CFUNC(addKeybind);

[
    _category, QGVAR(HangUpCall),
    [LSTRING(hangUpCall), LSTRING(hangUpCallTooltip)], {
        if (isNil QGVAR(CallService)) exitWith { false };
        GVAR(CallService) call ["hangUp", []]
    }, {}, [DIK_P, [false, true, false]]
] call CFUNC(addKeybind);

[
    _category, QGVAR(MuteCall),
    [LSTRING(muteCall), LSTRING(muteCallTooltip)], {
        if (isNil QGVAR(CallService)) exitWith { false };
        GVAR(CallService) call ["toggleMute", []]
    }, {}, [DIK_P, [false, false, true]]
] call CFUNC(addKeybind);
