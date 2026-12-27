/**
 * @file smog_probe.cpp
 * @brief Contains the code of the class SmogProbe.
 */

#include "smog_probe.h"

#include <godot_cpp/core/class_db.hpp>

using namespace godot;

void SmogProbe::_bind_methods()
{
    ClassDB::bind_method(D_METHOD("add", "a", "b"), &SmogProbe::add);

    ClassDB::bind_method(D_METHOD("set_step_count", "count"), &SmogProbe::set_step_count);
    ClassDB::bind_method(D_METHOD("get_step_count"), &SmogProbe::get_step_count);
    ADD_PROPERTY(PropertyInfo(Variant::INT, "step_count"), "set_step_count", "get_step_count");

    ClassDB::bind_method(D_METHOD("mix_steps", "seed", "steps"), &SmogProbe::mix_steps);
    ClassDB::bind_method(D_METHOD("run"), &SmogProbe::run);
    ADD_SIGNAL(MethodInfo("probe_finished", PropertyInfo(Variant::INT, "result")));

    ClassDB::bind_method(D_METHOD("set_body_distance", "distance"), &SmogProbe::set_body_distance);
    ClassDB::bind_method(D_METHOD("get_body_distance"), &SmogProbe::get_body_distance);
    ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "body_distance"), "set_body_distance",
                 "get_body_distance");
    ClassDB::bind_method(D_METHOD("needs_body", "agent", "player"), &SmogProbe::needs_body);

    ClassDB::bind_method(D_METHOD("describe", "value"), &SmogProbe::describe);
    ClassDB::bind_method(D_METHOD("make_card", "name"), &SmogProbe::make_card);
}

int64_t SmogProbe::add(int64_t p_a, int64_t p_b) const
{
    return p_a + p_b;
}

void SmogProbe::set_step_count(int64_t p_count)
{
    ERR_FAIL_COND_MSG(p_count < 0, "step_count must not be negative.");
    step_count = p_count;
}

int64_t SmogProbe::get_step_count() const
{
    return step_count;
}

// Each step needs the result of the previous step. The compiler
// thus cannot remove the loop, and the time test stays valid.
int64_t SmogProbe::mix_steps(int64_t p_seed, int64_t p_steps) const
{
    int64_t value = p_seed;
    for (int64_t i = 0; i < p_steps; i++)
    {
        value = (value * 1103515245 + 12345) & 0x7fffffff;
    }
    return value;
}

bool SmogProbe::needs_body(Vector3 agent, Vector3 player) const
{
    float distance = agent.distance_to(player);
    return distance < body_distance;
}

void SmogProbe::run()
{
    emit_signal("probe_finished", mix_steps(1, step_count));
}

String SmogProbe::describe(const Variant& p_value) const
{
    switch (p_value.get_type())
    {
    case Variant::INT: return "int: " + String::num_int64(p_value);
    case Variant::STRING: return "String: " + String(p_value);
    case Variant::OBJECT:
    {
        const AgentCard* card = Object::cast_to<AgentCard>(p_value);
        if (card != nullptr)
        {
            return "AgentCard: " + card->get_agent_name();
        }
        return "a different or null object";
    }
    default: return "type: " + Variant::get_type_name(p_value.get_type());
    }
}

Ref<AgentCard> SmogProbe::make_card(const String& p_name) const
{
    Ref<AgentCard> card;
    card.instantiate();
    card->set_agent_name(p_name);
    return card;
}
