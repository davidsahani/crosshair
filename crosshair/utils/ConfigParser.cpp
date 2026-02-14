#include "ConfigParser.hpp"
#include <iniparser.hpp>

ConfigEntries ConfigParser::GetConfigEntries(const INIParser *ini) {
    ConfigEntries entries;
    constexpr const char section[] = "crosshair";
    entries.posX = ini->GetInt(section, "pos_x", -1); // -1 means center
    entries.posY = ini->GetInt(section, "pos_y", -1); // -1 means center
    entries.size = ini->GetInt(section, "size", 0); // 0 means original size
    entries.color = ini->GetString(section, "color", ""); // empty means use default color
    entries.path = ini->GetString(section, "path", ""); // empty means use default crosshair
    return entries;
}
