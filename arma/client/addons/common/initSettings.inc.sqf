// Light or dark for the Forge web screens (tablet apps, bank, ATM, garage,
// store). Client only: each player picks their own, and CBA keeps it in the
// player's profile. The tablet's home screen changes it too.
[
    QGVAR(uiTheme), "LIST",
    [LSTRING(uiTheme), LSTRING(uiThemeTooltip)],
    _category,
    [["phone", "light", "dark"], [LSTRING(uiThemePhone), LSTRING(uiThemeLight), LSTRING(uiThemeDark)], 0],
    0,
    { [] call FUNC(refreshUITheme) }
] call CBA_fnc_addSetting;
