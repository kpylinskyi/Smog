/**
 * @file smog_probe.h
 * @brief Declares the class SmogProbe.
 */

#pragma once

#include "agent_card.h"

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/variant/variant.hpp>

/**
 * @brief A test class for the connection between Godot and C++.
 *
 * The class is not a part of the game. It contains one example of each interface element:
 * a method, a property, a signal, a Variant argument and a Ref return value.
 *
 * The GDScript class ProbeGd does the same calculation, so a test can compare the two languages.
 *
 * Signal `probe_finished(result: int)`: run() sends this signal when the calculation is complete.
 */
class SmogProbe : public godot::Node
{
    GDCLASS(SmogProbe, godot::Node)

    /** The number of steps that run() calculates. */
    int64_t step_count = 1000;

    /**
     * The radius of the life bubble around the player, in meters.
     * An agent has a body only inside this radius.
     */
    float body_distance = 60.0f;

protected:
    /** @brief Tells Godot which methods, properties and signals this class has. */
    static void _bind_methods();

public:
    /**
     * @brief Adds two numbers.
     * @param p_a The first number.
     * @param p_b The second number.
     * @return The sum of the two numbers.
     */
    int64_t add(int64_t p_a, int64_t p_b) const;

    /**
     * @brief Sets the number of steps for run().
     *
     * If the number is negative, the function prints an error and keeps the old value.
     *
     * @param p_count The new number of steps. It must be 0 or more.
     */
    void set_step_count(int64_t p_count);

    /**
     * @brief Gives the number of steps for run().
     * @return The present number of steps.
     */
    int64_t get_step_count() const;

    /**
     * @brief Calculates a series of numbers. The time test uses this work.
     *
     * Each step needs the result of the previous step.
     * The compiler thus cannot remove the loop.
     *
     * @param p_seed The first value of the series.
     * @param p_steps The number of steps. With 0 steps, the result is p_seed.
     * @return The last value of the series.
     */
    int64_t mix_steps(int64_t p_seed, int64_t p_steps) const;

    /**
     * @brief Sets the radius of the life bubble around the player.
     * @param distance The new radius in meters.
     */
    void set_body_distance(float distance) { body_distance = distance; }

    /**
     * @brief Gives the radius of the life bubble around the player.
     * @return The present radius in meters. The default value is 60.
     */
    float get_body_distance() const { return body_distance; }

    /**
     * @brief Tells if an agent is near the player and thus needs a body.
     * @param agent The position of the agent.
     * @param player The position of the player.
     * @return True if the distance is less than body_distance. At the same distance, it is false.
     */
    bool needs_body(godot::Vector3 agent, godot::Vector3 player) const;

    /** @brief Calculates step_count steps and sends the signal probe_finished. */
    void run();

    /**
     * @brief Writes the type and the content of a value as text.
     * @param p_value A value of any type.
     * @return The text, for example "int: 60" or "AgentCard: Ala".
     */
    godot::String describe(const godot::Variant& p_value) const;

    /**
     * @brief Makes a new card.
     * @param p_name The name of the agent on the card.
     * @return A reference to the card. The card exists while a reference to it exists.
     */
    godot::Ref<AgentCard> make_card(const godot::String& p_name) const;
};
