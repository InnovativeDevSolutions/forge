#include "script_component.hpp"

SERVER_ONLY;

if (isNil QGVAR(HeadquartersService)) then { call FUNC(initHeadquartersService); };
GVAR(HeadquartersService) call ["load", []];
