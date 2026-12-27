/**
 * @file agent_card.h
 * @brief Declares the class AgentCard.
 */

#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/string.hpp>

/**
 * @brief A small data object with the name of one agent.
 *
 * The class shows how Godot controls the lifetime of a RefCounted object.
 * Godot deletes the card when no variable holds a reference to it.
 * The class counts all cards, so a test can prove this.
 */
class AgentCard : public godot::RefCounted
{
    GDCLASS(AgentCard, godot::RefCounted)

    /** The name of the agent. */
    godot::String agent_name = "unnamed";
    /** The number of cards that exist now. All cards share this value. */
    inline static int live_count = 0;

protected:
    /** @brief Tells Godot which methods and properties this class has. */
    static void _bind_methods();

public:
    /** @brief Makes a card and adds 1 to the number of cards. */
    AgentCard();

    /** @brief Deletes the card and subtracts 1 from the number of cards. */
    ~AgentCard();

    /**
     * @brief Sets the name of the agent.
     * @param p_name The new name.
     */
    void set_agent_name(const godot::String& p_name);

    /**
     * @brief Gives the name of the agent.
     * @return The present name. The default name is "unnamed".
     */
    godot::String get_agent_name() const;

    /**
     * @brief Gives the number of cards that exist now.
     * @return The number of cards.
     */
    static int get_live_count();
};
