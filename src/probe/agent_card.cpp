/**
 * @file agent_card.cpp
 * @brief Contains the code of the class AgentCard.
 */

#include "agent_card.h"

#include <godot_cpp/core/class_db.hpp>

using namespace godot;

void AgentCard::_bind_methods()
{
    ClassDB::bind_method(D_METHOD("set_agent_name", "name"), &AgentCard::set_agent_name);
    ClassDB::bind_method(D_METHOD("get_agent_name"), &AgentCard::get_agent_name);
    ADD_PROPERTY(PropertyInfo(Variant::STRING, "agent_name"), "set_agent_name", "get_agent_name");

    ClassDB::bind_static_method("AgentCard", D_METHOD("get_live_count"),
                                &AgentCard::get_live_count);
}

AgentCard::AgentCard()
{
    live_count++;
}

AgentCard::~AgentCard()
{
    live_count--;
}

void AgentCard::set_agent_name(const String& p_name)
{
    agent_name = p_name;
}

String AgentCard::get_agent_name() const
{
    return agent_name;
}

int AgentCard::get_live_count()
{
    return live_count;
}
