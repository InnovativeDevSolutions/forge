(function () {
    const StorefrontApp = (window.StorefrontApp = window.StorefrontApp || {});
    const { h } = StorefrontApp.runtime;
    const actions = StorefrontApp.actions;
    const media = StorefrontApp.media;
    const scopeAttr = "data-ui-store-cards";

    StorefrontApp.componentFns = StorefrontApp.componentFns || {};

    function createGrid(className, children) {
        if (
            className === "is-products" &&
            media &&
            typeof media.scheduleTextureObservation === "function"
        ) {
            media.scheduleTextureObservation();
        }

        return h(
            "div",
            {
                [scopeAttr]: "",
                className: "catalog-grid-shell",
            },
            h(
                "div",
                {
                    className: `catalog-grid ${className}`,
                    "data-preserve-scroll-id": "catalog-grid",
                },
                children,
            ),
        );
    }

    function formatDescription(description, fallbackValue) {
        const rawDescription = String(description || "").trim();
        if (!rawDescription) {
            return fallbackValue;
        }

        const htmlDescription = rawDescription
            .replace(/<\s*br\s*\/?\s*>/gi, "\n")
            .replace(/<\/\s*p\s*>/gi, "\n")
            .replace(/<\s*li\s*>/gi, "- ")
            .replace(/<\/\s*li\s*>/gi, "\n");
        const scratch = document.createElement("div");
        scratch.innerHTML = htmlDescription;

        const textDescription = String(
            scratch.textContent || scratch.innerText || "",
        )
            .replace(/\u00a0/g, " ")
            .replace(/[ \t]+\n/g, "\n")
            .replace(/\n{3,}/g, "\n\n")
            .trim();

        return textDescription || fallbackValue;
    }

    StorefrontApp.componentFns.CategoryCard = function CategoryCard(category) {
        return h(
            "button",
            {
                key: "category:" + category.id,
                type: "button",
                className: "card-button",
                onClick: () => actions.selectCategory(category.id),
            },
            h("span", { className: "card-kicker" }, "Department"),
            h("strong", { className: "card-label" }, category.label),
            h(
                "p",
                { className: "card-copy" },
                "Open this department and move into staged inventory browsing.",
            ),
        );
    };

    StorefrontApp.componentFns.SubcategoryCard = function SubcategoryCard(
        category,
        slotType,
    ) {
        return h(
            "button",
            {
                key: "slot:" + category.id,
                type: "button",
                className: "card-button",
                onClick: () => actions.selectSubcategory(category.id, slotType),
            },
            h(
                "span",
                { className: "card-kicker" },
                slotType === "vehicle" ? "Vehicle Class" : "Weapon Slot",
            ),
            h("strong", { className: "card-label" }, category.label),
            h(
                "p",
                { className: "card-copy" },
                "Open the next tier and review product previews for this selection.",
            ),
        );
    };

    StorefrontApp.componentFns.ProductCard = function ProductCard(
        item,
        quantityInCart,
    ) {
        const textureState =
            media && typeof media.getTextureState === "function"
                ? media.getTextureState(item.image)
                : { isVisible: true };
        const textureSource =
            media && typeof media.getTextureSource === "function"
                ? media.getTextureSource(item.image)
                : "";
        const description = formatDescription(
            item.description,
            item.className || item.code,
        );
        const tags = [
            item.sideLabel ? item.sideLabel : "",
            item.factionName ? item.factionName : "",
        ].filter(Boolean);

        return h(
            "article",
            { key: "item:" + item.code, className: "product-card" },
            h(
                "div",
                {
                    className: "product-image",
                    "data-store-texture-path": item.image || "",
                },
                textureSource
                    ? h("img", {
                          className: "product-image-asset",
                          src: textureSource,
                          alt: item.name,
                          loading: "lazy",
                      })
                    : textureState.isVisible
                      ? "Loading Image"
                      : "Image Placeholder",
            ),
            h(
                "div",
                { className: "product-meta" },
                h(
                    "span",
                    { className: "product-code" },
                    item.type || item.code || item.className,
                ),
                tags.length > 0
                    ? h(
                          "div",
                          { className: "product-tags" },
                          tags.map((tag) =>
                              h("span", { className: "product-tag" }, tag),
                          ),
                      )
                    : null,
                h("strong", { className: "product-name" }, item.name),
            ),
            h("p", { className: "product-copy" }, description),
            h(
                "div",
                { className: "product-footer" },
                h(
                    "span",
                    { className: "product-price" },
                    item.price || "Pending",
                ),
                h(
                    "div",
                    {
                        style: {
                            display: "flex",
                            alignItems: "center",
                            gap: "0.55rem",
                        },
                    },
                    quantityInCart > 0
                        ? h(
                              "span",
                              { className: "product-qty" },
                              quantityInCart,
                          )
                        : null,
                    h(
                        "button",
                        {
                            type: "button",
                            className: "store-btn store-btn-primary",
                            onClick: () => actions.addToCart(item),
                        },
                        "Add to Cart",
                    ),
                ),
            ),
        );
    };

    StorefrontApp.componentFns.EmptyStateCard = function EmptyStateCard({
        title,
        copy,
        actionLabel,
        onAction,
    }) {
        return h(
            "article",
            { className: "empty-state" },
            h("span", { className: "empty-state-kicker" }, "No Results"),
            h("strong", { className: "card-label" }, title),
            h("p", { className: "empty-state-copy" }, copy),
            actionLabel && typeof onAction === "function"
                ? h(
                      "button",
                      {
                          type: "button",
                          className: "store-btn store-btn-secondary",
                          onClick: onAction,
                      },
                      actionLabel,
                  )
                : null,
        );
    };

    StorefrontApp.componentFns.CategoryGrid = function CategoryGrid(children) {
        return createGrid("is-categories", children);
    };

    StorefrontApp.componentFns.SubcategoryGrid = function SubcategoryGrid(
        children,
    ) {
        return createGrid("is-subcategories", children);
    };

    StorefrontApp.componentFns.ProductGrid = function ProductGrid(children) {
        return createGrid("is-products", children);
    };

    StorefrontApp.componentFns.CatalogPager = function CatalogPager({
        currentPage,
        totalPages,
        startIndex,
        endIndex,
        totalItems,
    }) {
        return h(
            "div",
            {
                [scopeAttr]: "",
                className: "catalog-pager-shell",
            },
            h(
                "div",
                { className: "catalog-pager" },
                h(
                    "div",
                    { className: "catalog-pager-meta" },
                    h("span", { className: "card-kicker" }, "Catalog Page"),
                    h(
                        "span",
                        { className: "catalog-pager-summary" },
                        totalItems > 0
                            ? `Showing ${startIndex}-${endIndex} of ${totalItems} items`
                            : "No items available",
                    ),
                ),
                h(
                    "div",
                    { className: "catalog-pager-actions" },
                    h(
                        "button",
                        {
                            type: "button",
                            className: "store-btn store-btn-secondary",
                            disabled: currentPage <= 1,
                            onClick: () => actions.goToPreviousCatalogPage(),
                        },
                        "Previous",
                    ),
                    h(
                        "span",
                        { className: "catalog-pager-page" },
                        `Page ${currentPage} / ${totalPages}`,
                    ),
                    h(
                        "button",
                        {
                            type: "button",
                            className: "store-btn store-btn-secondary",
                            disabled: currentPage >= totalPages,
                            onClick: () =>
                                actions.goToNextCatalogPage(totalPages),
                        },
                        "Next",
                    ),
                ),
            ),
        );
    };
})();
