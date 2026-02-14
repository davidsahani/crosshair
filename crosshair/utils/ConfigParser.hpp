#pragma once
#include <string>

class INIParser;

struct ConfigEntries
{
    int posX;
    int posY;
    int size;
    std::string color;
    std::string path;
};

namespace ConfigParser
{
    ConfigEntries GetConfigEntries(const INIParser *ini);
} // namespace ConfigParser
