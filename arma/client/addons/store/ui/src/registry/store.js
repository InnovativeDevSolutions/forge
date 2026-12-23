(function () {
    const StorefrontApp = (window.StorefrontApp = window.StorefrontApp || {});
    const { createSignal } = StorefrontApp.runtime;
    const SharedLogic = (window.SharedLogic = window.SharedLogic || {});

    SharedLogic.createStorefrontStore = function createStorefrontStore({
        createSignal,
    }) {
        function toPlainText(value) {
            return String(value || "")
                .replace(/<[^>]*>/g, " ")
                .toLowerCase();
        }

        function normalizeCatalogItem(item, categoryKey) {
            const department = StorefrontApp.data.departments.find(
                (entry) => entry.id === categoryKey,
            );
            const description = toPlainText(item?.description);
            const priceValue = Number(
                item?.priceValue ??
                    String(item?.price || "0").replace(/[^0-9.-]+/g, ""),
            );

            return {
                department: categoryKey,
                priceValue: Number.isFinite(priceValue) ? priceValue : 0,
                searchName: toPlainText(item?.name || item?.displayName),
                searchKind: [
                    item?.className || item?.code,
                    item?.type,
                    department?.label,
                    department?.group,
                ]
                    .map(toPlainText)
                    .join(" "),
                searchDetail: [
                    item?.sideLabel,
                    item?.factionName,
                    item?.sourceAuthor,
                    item?.sourceDLC,
                    // The server's stand-in text would match words such as
                    // "inventory" on every item without a description.
                    /^live .* generated from the game inventory\.$/.test(
                        description.trim(),
                    )
                        ? ""
                        : description,
                ]
                    .map(toPlainText)
                    .join(" "),
                className: String(item?.className || item?.code || ""),
                code: String(item?.code || item?.className || ""),
                name: String(item?.name || item?.displayName || ""),
                description: String(item?.description || ""),
                price: String(item?.price || ""),
                image: String(item?.image || ""),
                type: String(item?.type || ""),
                category: String(item?.category || ""),
                entryKind: String(item?.entryKind || "item"),
                side: String(item?.side || ""),
                sideLabel: String(item?.sideLabel || ""),
                faction: String(item?.faction || ""),
                factionName: String(item?.factionName || ""),
                quantity: Math.max(0, Number(item?.quantity || 0)),
            };
        }

        function normalizeCartItem(item) {
            return {
                code: String(item?.code || ""),
                name: String(item?.name || ""),
                price: String(item?.price || "$0"),
                image: String(item?.image || ""),
                category: String(item?.category || ""),
                entryKind: String(item?.entryKind || "item"),
                quantity: Math.max(1, Number(item?.quantity || 1)),
            };
        }

        class StorefrontStore {
            constructor() {
                [this.getView, this.setView] = createSignal("categories");
                [this.getSelectedCategory, this.setSelectedCategory] =
                    createSignal("");
                [this.getSelectedWeaponSlot, this.setSelectedWeaponSlot] =
                    createSignal("");
                [this.getSelectedVehicleSlot, this.setSelectedVehicleSlot] =
                    createSignal("");
                [this.getCartOpen, this.setCartOpen] = createSignal(false);
                [this.getSearchQuery, this.setSearchQuery] = createSignal("");
                [this.getCartItems, this.setCartItems] = createSignal([]);
                [this.getCatalogItemsByKey, this.setCatalogItemsByKey] =
                    createSignal({});
                // Categories are requested one at a time: catalogRequestKey is
                // the one in flight and catalogQueue holds the rest.
                [this.getCatalogRequestKey, this.setCatalogRequestKey] =
                    createSignal("");
                [this.getCatalogQueue, this.setCatalogQueue] = createSignal([]);
                [this.getCatalogFailedKeys, this.setCatalogFailedKeys] =
                    createSignal([]);
                [this.getSearchDraft, this.setSearchDraft] = createSignal("");
                [this.getTypeFilter, this.setTypeFilter] = createSignal("");
                [this.getAffordableOnly, this.setAffordableOnly] =
                    createSignal(false);
                [this.getSortOrder, this.setSortOrder] = createSignal("match");
                // Goes up when balances change; storeConfig isn't a signal.
                [this.getConfigVersion, this.setConfigVersion] =
                    createSignal(0);
                [this.getCatalogPage, this.setCatalogPage] = createSignal(1);
                [this.getNotice, this.setNotice] = createSignal({
                    type: "",
                    text: "",
                });
                [this.getIsCheckingOut, this.setIsCheckingOut] =
                    createSignal(false);
                [this.getSelectedPaymentSource, this.setSelectedPaymentSource] =
                    createSignal("");
            }

            resetToCategories() {
                this.setView("categories");
                this.setSelectedCategory("");
                this.setSelectedWeaponSlot("");
                this.setSelectedVehicleSlot("");
                this.setCatalogPage(1);
            }

            openWeaponsRoot() {
                this.setView("weapons");
                this.setSelectedCategory("weapons");
                this.setSelectedWeaponSlot("");
                this.setSelectedVehicleSlot("");
                this.setCatalogPage(1);
            }

            openVehiclesRoot() {
                this.setView("vehicles");
                this.setSelectedCategory("vehicles");
                this.setSelectedVehicleSlot("");
                this.setSelectedWeaponSlot("");
                this.setCatalogPage(1);
            }

            resetCatalogPage() {
                this.setCatalogPage(1);
            }

            setCatalogPageNumber(page) {
                const nextPage = Math.max(1, Number(page || 1));
                this.setCatalogPage(nextPage);
            }

            selectCategory(category) {
                this.setSelectedCategory(category);
                this.setSelectedWeaponSlot("");
                this.setSelectedVehicleSlot("");
                this.setCatalogPage(1);

                if (category === "weapons") {
                    this.openWeaponsRoot();
                    return;
                }

                if (category === "vehicles") {
                    this.openVehiclesRoot();
                    return;
                }

                this.setView("items");
            }

            selectSubcategory(subcategory, slotType) {
                if (slotType === "vehicle") {
                    this.setSelectedVehicleSlot(subcategory);
                    this.setSelectedWeaponSlot("");
                } else {
                    this.setSelectedWeaponSlot(subcategory);
                    this.setSelectedVehicleSlot("");
                }

                this.setCatalogPage(1);
                this.setView("items");
            }

            // Replace what is waiting to load. The request in flight finishes.
            queueCategories(categoryKeys) {
                const loaded = this.getCatalogItemsByKey();
                const active = this.getCatalogRequestKey();
                const missing = categoryKeys.filter(
                    (key) => !Array.isArray(loaded[key]),
                );

                this.setCatalogFailedKeys((failed) =>
                    failed.filter((key) => !missing.includes(key)),
                );
                this.setCatalogQueue(missing.filter((key) => key !== active));
            }

            // Take the next waiting category, or "" if one is already in
            // flight or none are left.
            startNextCategoryRequest() {
                const [nextKey, ...rest] = this.getCatalogQueue();
                if (!nextKey || this.getCatalogRequestKey()) {
                    return "";
                }

                this.setCatalogQueue(rest);
                this.setCatalogRequestKey(nextKey);
                return nextKey;
            }

            finishCategoryRequest(category, failed) {
                const activeKey = this.getCatalogRequestKey();
                const categoryKey =
                    String(category || "")
                        .trim()
                        .toLowerCase() || activeKey;

                if (failed && categoryKey) {
                    this.setCatalogFailedKeys((failedKeys) => [
                        ...failedKeys.filter((key) => key !== categoryKey),
                        categoryKey,
                    ]);
                } else {
                    this.setCatalogFailedKeys((failedKeys) =>
                        failedKeys.filter((key) => key !== categoryKey),
                    );
                }

                if (activeKey === categoryKey) {
                    this.setCatalogRequestKey("");
                }
            }

            hydrateCategoryItems(payload) {
                const categoryKey = String(payload?.category || "")
                    .trim()
                    .toLowerCase();
                const items = Array.isArray(payload?.items)
                    ? payload.items
                    : [];

                if (!categoryKey) {
                    this.finishCategoryRequest("");
                    return;
                }

                this.setCatalogItemsByKey((currentItemsByKey) =>
                    Object.assign({}, currentItemsByKey, {
                        [categoryKey]: items.map((item) =>
                            normalizeCatalogItem(item, categoryKey),
                        ),
                    }),
                );

                this.finishCategoryRequest(categoryKey);
            }

            ensureSelectedPaymentSource(storeConfig) {
                const paymentSources = Array.isArray(
                    storeConfig?.paymentSources,
                )
                    ? storeConfig.paymentSources
                    : [];
                const currentSource = String(
                    this.getSelectedPaymentSource() || "",
                ).trim();
                const enabledIds = paymentSources
                    .filter((source) => source?.enabled !== false)
                    .map((source) => String(source?.id || "").trim())
                    .filter(Boolean);

                if (currentSource && enabledIds.includes(currentSource)) {
                    return;
                }

                // Preselect the server's default source, or the first one the
                // player can use, so the dropdown starts on a working choice.
                const defaultSource = String(
                    storeConfig?.defaultPaymentSource || "",
                ).trim();

                this.setSelectedPaymentSource(
                    enabledIds.includes(defaultSource)
                        ? defaultSource
                        : enabledIds[0] || "",
                );
            }

            navigateToBreadcrumb(target) {
                switch (target) {
                    case "categories":
                        this.resetToCategories();
                        return true;
                    case "weapons":
                        this.openWeaponsRoot();
                        return true;
                    case "vehicles":
                        this.openVehiclesRoot();
                        return true;
                    default:
                        return false;
                }
            }

            hydrateFromPayload(payload) {
                const cartItems = Array.isArray(payload?.cartItems)
                    ? payload.cartItems
                    : [];

                this.setCartItems(cartItems.map(normalizeCartItem));
                this.setCartOpen(false);
                this.setIsCheckingOut(false);
                this.setCatalogItemsByKey({});
                this.setCatalogRequestKey("");
                this.setCatalogQueue([]);
                this.setCatalogFailedKeys([]);
                this.setCatalogPage(1);
                this.setConfigVersion((version) => version + 1);
                this.ensureSelectedPaymentSource(payload?.storeConfig || {});
            }

            hydrateStoreConfig(payload) {
                const cartItems = Array.isArray(payload?.cartItems)
                    ? payload.cartItems
                    : [];

                this.setCartItems(cartItems.map(normalizeCartItem));
                this.setCartOpen(false);
                this.setIsCheckingOut(false);
                this.setConfigVersion((version) => version + 1);
                this.ensureSelectedPaymentSource(payload?.storeConfig || {});
            }
        }

        return new StorefrontStore();
    };

    StorefrontApp.store = SharedLogic.createStorefrontStore({
        createSignal,
    });
})();
