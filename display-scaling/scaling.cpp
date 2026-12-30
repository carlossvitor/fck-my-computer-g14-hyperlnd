#include <cerrno>
#include <cstring>
#include <memory>
#include <stdexcept>

#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <lua.hpp>
#include <xf86drm.h>
#include <xf86drmMode.h>

static SDispatchResult setScaling(const std::string& argument) {
    if (argument != "full" && argument != "aspect")
        return {.success = false, .error = "Use full or aspect."};

    for (const auto& backend : g_pCompositor->m_aqBackend->getImplementations()) {
        const int fd = backend->drmFD();
        if (fd < 0 || !drmIsMaster(fd))
            continue;

        const std::unique_ptr<drmModeRes, decltype(&drmModeFreeResources)> resources(drmModeGetResources(fd), drmModeFreeResources);
        if (!resources)
            continue;

        for (int index = 0; index < resources->count_connectors; ++index) {
            const std::unique_ptr<drmModeConnector, decltype(&drmModeFreeConnector)> connector(
                drmModeGetConnectorCurrent(fd, resources->connectors[index]), drmModeFreeConnector);
            if (!connector || connector->connector_type != DRM_MODE_CONNECTOR_eDP ||
                connector->connector_type_id != 1 || connector->connection != DRM_MODE_CONNECTED)
                continue;

            if (argument == "full") {
                const std::unique_ptr<drmModeEncoder, decltype(&drmModeFreeEncoder)> encoder(
                    drmModeGetEncoder(fd, connector->encoder_id), drmModeFreeEncoder);
                const std::unique_ptr<drmModeCrtc, decltype(&drmModeFreeCrtc)> crtc(
                    encoder ? drmModeGetCrtc(fd, encoder->crtc_id) : nullptr, drmModeFreeCrtc);
                if (!crtc || !crtc->mode_valid || crtc->mode.hdisplay != 1650 || crtc->mode.vdisplay != 1200)
                    return {.success = false, .error = "Confirm 1650x1200 in Folio before stretching."};
            }

            for (int property = 0; property < connector->count_props; ++property) {
                const std::unique_ptr<drmModePropertyRes, decltype(&drmModeFreeProperty)> info(
                    drmModeGetProperty(fd, connector->props[property]), drmModeFreeProperty);
                if (!info || std::strcmp(info->name, "scaling mode") != 0)
                    continue;

                const auto value = argument == "full" ? DRM_MODE_SCALE_FULLSCREEN : DRM_MODE_SCALE_ASPECT;
                const std::unique_ptr<drmModeAtomicReq, decltype(&drmModeAtomicFree)> request(drmModeAtomicAlloc(), drmModeAtomicFree);
                if (!request || drmModeAtomicAddProperty(request.get(), connector->connector_id, info->prop_id, value) < 0)
                    return {.success = false, .error = "Could not prepare the DRM display change."};
                if (drmModeAtomicCommit(fd, request.get(), DRM_MODE_ATOMIC_ALLOW_MODESET | DRM_MODE_ATOMIC_TEST_ONLY, nullptr) != 0 ||
                    drmModeAtomicCommit(fd, request.get(), DRM_MODE_ATOMIC_ALLOW_MODESET, nullptr) != 0)
                    return {.success = false, .error = std::string("DRM: ") + std::strerror(errno)};
                return {};
            }
        }
    }
    return {.success = false, .error = "eDP-1 does not expose a DRM scaling mode in this session."};
}

static int luaSetScaling(lua_State* lua) {
    const char* argument = luaL_checkstring(lua, 1);
    {
        const auto result = setScaling(argument);
        if (result.success)
            return 0;
        lua_pushlstring(lua, result.error.data(), result.error.size());
    }
    return lua_error(lua);
}

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    if (std::strcmp(__hyprland_api_get_hash(), __hyprland_api_get_client_hash()) != 0)
        throw std::runtime_error("Incompatible Hyprland version.");
    if (!HyprlandAPI::addLuaFunction(handle, "folio_screen", "scaling", luaSetScaling))
        throw std::runtime_error("Could not register hl.plugin.folio_screen.scaling.");
    return {"folio-screen-scaling", "Escalonamento do eDP-1", "Local", "1.0"};
}
