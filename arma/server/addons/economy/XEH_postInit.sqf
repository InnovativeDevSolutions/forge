#include "script_component.hpp"

SERVER_ONLY;

if !(isNil QGVAR(MEconomyStore)) then {
    GVAR(MEconomyStore) call ["init", []];
};
