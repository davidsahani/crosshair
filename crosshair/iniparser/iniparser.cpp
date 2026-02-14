#pragma once
#include "iniparser.hpp"
#include "iniparser.h"
#include <cstdarg>

std::string g_lastError = "";

static int error_callback(const char *fmt, ...) {
    va_list args;
    va_start(args, fmt);

    // First, copy args for safe reuse
    va_list args_copy;
    va_copy(args_copy, args);
    int size = std::vsnprintf(nullptr, 0, fmt, args_copy);
    va_end(args_copy); // Clean up the copied list

    if (size > 0) {
        std::string buffer(size, '\0');
        std::vsnprintf(buffer.data(), size + 1, fmt, args);
        // Trim \n from the end of the string
        if (buffer.ends_with('\n')) {
            buffer.pop_back();
        }
        g_lastError = buffer;
    }

    va_end(args); // Clean up original args
    return size;
}

static inline std::string MakeKey(const char* section, const char* key) {
    return std::string(section) + ":" + std::string(key);
}


INIParser::INIParser(const std::string &filepath) {
    m_iniFilepath = filepath;
    m_dictionary = dictionary_new(0);
    iniparser_set_error_callback(error_callback);
}
INIParser::~INIParser() {
    iniparser_freedict(m_dictionary);
}

std::string INIParser::GetLastError() const {
    return g_lastError;
}

bool INIParser::LoadFile() {
    dictionary *dictionary = iniparser_load(m_iniFilepath.c_str());
    if (dictionary != NULL) {
        iniparser_freedict(m_dictionary);
        m_dictionary = dictionary;
    }
    return dictionary != NULL;
}

bool INIParser::SaveFile() const {
    FILE* file = fopen(m_iniFilepath.c_str(), "w");
    if (file != NULL) {
        iniparser_dump_ini(m_dictionary, file);
        fclose(file);
    }
    return file != NULL;
}

const char* INIParser::GetString(const char* section, const char* key, const char* default_value) const {
    const std::string key_str = MakeKey(section, key);
    return iniparser_getstring(m_dictionary, key_str.c_str(), default_value);
}

bool INIParser::GetBool(const char* section, const char* key, bool default_value) const {
    const std::string key_str = MakeKey(section, key);
    return iniparser_getboolean(m_dictionary, key_str.c_str(), default_value);
}

int INIParser::GetInt(const char* section, const char* key, int default_value) const {
    const std::string key_str = MakeKey(section, key);
    return iniparser_getint(m_dictionary, key_str.c_str(), default_value);
}

long INIParser::GetLong(const char* section, const char* key, long default_value) const {
    const std::string key_str = MakeKey(section, key);
    return iniparser_getlongint(m_dictionary, key_str.c_str(), default_value);
}

double INIParser::GetDouble(const char* section, const char* key, double default_value) const {
    const std::string key_str = MakeKey(section, key);
    return iniparser_getdouble(m_dictionary, key_str.c_str(), default_value);
}

int INIParser::SetString(const char* section, const char* key, const char* value) const {
    if (!iniparser_find_entry(m_dictionary, section)) {
        iniparser_set(m_dictionary, section, NULL);
    }
    const std::string key_str = MakeKey(section, key);
    return iniparser_set(m_dictionary, key_str.c_str(), value);
}

int INIParser::SetBool(const char* section, const char* key, bool value) const {
    return SetString(section, key, value ? "true" : "false");
}

int INIParser::SetInt(const char* section, const char* key, int value) const {
    std::string value_str = std::to_string(value);
    return SetString(section, key, value_str.c_str());
}

int INIParser::SetLong(const char* section, const char* key, long value) const {
    std::string value_str = std::to_string(value);
    return SetString(section, key, value_str.c_str());
}

int INIParser::SetDouble(const char* section, const char* key, double value) const {
    std::string value_str = std::to_string(value);
    return SetString(section, key, value_str.c_str());
}

bool INIParser::HasEntry(const char* entry) const {
    return iniparser_find_entry(m_dictionary, entry) != 0;
}

std::vector<const char*> INIParser::GetSections() const {
    std::vector<const char*> sections = {};

    const int nsec = iniparser_getnsec(m_dictionary);
    if (nsec <= 0) return sections; // no sections or error
    sections.reserve(nsec); // reserve space for all sections

    for (int i = 0; i < nsec; ++i) {
        sections.push_back(iniparser_getsecname(m_dictionary, i));
    }

    return sections;
}

std::vector<const char*> INIParser::GetKeys(const char* section) const {
    std::vector<const char*> keys = {};
    const int nkeys = iniparser_getsecnkeys(m_dictionary, section);
    if (nkeys > 0) {
        keys.resize(nkeys); // reserve space for all keys
        iniparser_getseckeys(m_dictionary, section, keys.data());
        
        // Strip section name from keys
        for (auto &key : keys) {
            const char *colon = strchr(key, ':');
            if (colon) {
                key = colon + 1;
            }
        }
    }
    return keys;
}

std::vector<INIParser::Entry> INIParser::GetEntries(const char* section) const {
    std::vector<Entry> entries = {};
    const std::vector<const char*> keys = GetKeys(section);
    const size_t nkeys = keys.size();
    entries.reserve(nkeys); // reserve space for all entries

    for (const char* key : keys) {
        const char* value = GetString(section, key, "");
        entries.push_back({key, value});
    }

    return entries;
}

void INIParser::RemoveKey(const char* section, const char* key) const {
    const std::string entry = MakeKey(section, key);
    iniparser_unset(m_dictionary, entry.c_str());
}

void INIParser::RemoveSection(const char* section) const {
    const std::vector<const char*> keys = GetKeys(section);
    const size_t nkeys = keys.size();
    for (size_t i = 0; i < nkeys; ++i) {
        const char* key = keys[i];
        iniparser_unset(m_dictionary, key);
    } // remove all keys in section

    iniparser_unset(m_dictionary, section);
}

bool INIParser::MoveSection(int old_index, int new_index) {
    return iniparser_movesection(m_dictionary, old_index, new_index) == 0;
}

bool INIParser::MoveKey(const char * section, const char * key, int new_index) {
    return iniparser_movekey(m_dictionary, section, key, new_index) == 0;
}
