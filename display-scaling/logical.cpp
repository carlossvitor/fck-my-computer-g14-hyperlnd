#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/state/MonitorState.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/layout/LayoutManager.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <lua.hpp>

static PHLMONITORREF target;
static Vector2D previous;

static void resizeDesktop(PHLMONITOR monitor, Vector2D size) {
    monitor->m_size = size;
    monitor->m_events.modeChanged.emit();
    Event::bus()->m_events.monitor.layoutChanged.emit();
    g_layoutManager->recalculateMonitor(monitor);
}

static void restore() {
    auto monitor = target.lock();
    target.reset();
    if (monitor && monitor->m_size == Vector2D(1650, 1200))
        resizeDesktop(monitor, previous);
}

static int setLogical(lua_State* lua) {
    if (!lua_toboolean(lua, 1)) {
        restore();
        return 0;
    }
    const auto& outputs = State::monitorState()->monitors();
    if (outputs.size() != 1 || outputs.front()->m_name != "eDP-2" || outputs.front()->m_scale != 1 ||
        outputs.front()->m_transformedSize != Vector2D(2880, 1800))
        return luaL_error(lua, "Select only eDP-2 at 2880x1800 and 100% scale.");
    if (!target)
        previous = outputs.front()->m_size;
    target = outputs.front();
    resizeDesktop(outputs.front(), {1650, 1200});
    return 0;
}

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    if (std::string_view(__hyprland_api_get_hash()) != __hyprland_api_get_client_hash())
        throw std::runtime_error("Incompatible Hyprland version.");
    if (!HyprlandAPI::addLuaFunction(handle, "folio_desktop", "resize", setLogical))
        throw std::runtime_error("Could not register the logical display mode.");
    return {"folio-logical", "Built-in display logical mode", "Local", "1.0"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    restore();
}
