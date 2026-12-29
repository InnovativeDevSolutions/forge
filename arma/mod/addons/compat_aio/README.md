# FORGE Shared Compat - AIO

Loads only with
[AIO - Arma Inventory Overhaul](https://github.com/MissHeda/Arma-Inventory-Overhaul)
(`skipWhenMissingDependencies = 1` with `aio_items` in `requiredAddons`).

AIO decides what an item is by its config type, and takes `type = 4096` for
binoculars. Most items of Modern ATAK (COMSPEC) have that type without being
binoculars, so AIO could not move them: not onto the player, into a container
or onto the ground. This addon corrects AIO's entry for every class that has
`type = 4096` and `simulation = "ItemMineDetector"`, whichever mod it is from.

It must be loaded on the server as well, which moves the items of shared
containers. It changes data internal to AIO (`aio_items_fnc_getFacts`,
`aio_items_info`; checked with AIO 0.7.46), so test it again after AIO updates.
It is not needed once AIO makes this distinction itself.
