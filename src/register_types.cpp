/**
 * @file register_types.cpp
 * @brief Tells Godot which C++ classes the library contains.
 *
 * Add one GDREGISTER_CLASS line for each new class.
 */

#include "probe/agent_card.h"
#include "probe/smog_probe.h"

#include <gdextension_interface.h>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;

/**
 * @brief Registers all classes of the library.
 *
 * Godot calls this function one time for each level of its start.
 * The function does its work only at the scene level, because Node classes exist from there.
 *
 * @param p_level The present level of the start.
 */
static void initialize_smog(ModuleInitializationLevel p_level)
{
    if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE)
    {
        return;
    }
    GDREGISTER_CLASS(AgentCard);
    GDREGISTER_CLASS(SmogProbe);
}

/**
 * @brief Removes the global data of the library when Godot closes.
 *
 * The library has no global data at this time, so the function is empty.
 *
 * @param p_level The present level of the stop.
 */
static void uninitialize_smog(ModuleInitializationLevel p_level)
{
    // There is no global data to remove.
}

extern "C"
{
    /**
     * @brief The entry point of the library. Godot calls this function first.
     *
     * The file smog.gdextension contains the name of this function in entry_symbol.
     *
     * @param p_get_proc_address A function that finds the functions of the engine.
     * @param p_library The handle of this library.
     * @param r_initialization The function writes the start and stop functions here.
     * @return True if the start was successful.
     */
    GDExtensionBool GDE_EXPORT smog_library_init(
        GDExtensionInterfaceGetProcAddress p_get_proc_address, GDExtensionClassLibraryPtr p_library,
        GDExtensionInitialization* r_initialization)
    {
        GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);

        init_obj.register_initializer(initialize_smog);
        init_obj.register_terminator(uninitialize_smog);
        init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);

        return init_obj.init();
    }
}
