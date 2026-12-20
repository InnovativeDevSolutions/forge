(function () {
    const TabletApp = (window.TabletApp = window.TabletApp || {});
    const { batch, createSignal } = TabletApp.runtime;

    // The tablet's state, sent by fnc_initTablet.sqf (buildState) to both
    // the home screen and the bezel keys.
    class TabletStore {
        constructor() {
            [this.getTime, this.setTime] = createSignal("--:--");
            [this.getDate, this.setDate] = createSignal([]);
            [this.getPlayer, this.setPlayer] = createSignal("");
            [this.getApps, this.setApps] = createSignal([]);
            [this.getActiveApp, this.setActiveApp] = createSignal("");
            [this.getThemeMode, this.setThemeMode] = createSignal("phone");
            this.appsKey = "";
        }

        applyState(state) {
            batch(() => {
                this.setTime(state.time || "--:--");
                this.setDate(Array.isArray(state.date) ? state.date : []);
                this.setPlayer(state.player || "");
                this.setActiveApp(state.activeApp || "");
                this.setThemeMode(state.themeMode || "phone");

                // The clock is resent every few seconds; only redraw the
                // apps when they change.
                const apps = state.apps || [];
                const appsKey = JSON.stringify(apps);
                if (appsKey !== this.appsKey) {
                    this.appsKey = appsKey;
                    this.setApps(apps);
                }
            });
        }
    }

    TabletApp.store = new TabletStore();
})();
