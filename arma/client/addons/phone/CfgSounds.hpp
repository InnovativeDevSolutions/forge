// Made by tools/make-phone-sounds.py.
class CfgSounds {
    sounds[] += {QGVAR(ring), QGVAR(ringback), QGVAR(connected), QGVAR(ended)};

    class GVAR(ring) {
        name = QGVAR(ring);
        sound[] = {QPATHTOF2(sounds\ring.wav), 1, 1};
        titles[] = {};
    };
    class GVAR(ringback) {
        name = QGVAR(ringback);
        sound[] = {QPATHTOF2(sounds\ringback.wav), 1, 1};
        titles[] = {};
    };
    class GVAR(connected) {
        name = QGVAR(connected);
        sound[] = {QPATHTOF2(sounds\connected.wav), 1, 1};
        titles[] = {};
    };
    class GVAR(ended) {
        name = QGVAR(ended);
        sound[] = {QPATHTOF2(sounds\ended.wav), 1, 1};
        titles[] = {};
    };
};
