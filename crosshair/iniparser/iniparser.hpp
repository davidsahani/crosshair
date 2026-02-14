#pragma once
#include <string>
#include <vector>
#include "dictionary.h"

class INIParser {
private:
    dictionary* m_dictionary = NULL;
    std::string m_iniFilepath;

public:
    INIParser(const std::string &filepath);
    ~INIParser();

    std::string GetLastError() const;

    bool LoadFile();
    bool SaveFile() const;
    std::string GetFilepath() const;

    const char* GetString(const char* section, const char* key, const char* default_value) const;
    bool GetBool(const char* section, const char* key, bool default_value) const;
    int GetInt(const char* section, const char* key, int default_value) const;
    long GetLong(const char* section, const char* key, long default_value) const;
    double GetDouble(const char* section, const char* key, double default_value) const;

    int SetString(const char* section, const char* key, const char* value) const;
    int SetBool(const char* section, const char* key, bool value) const;
    int SetInt(const char* section, const char* key, int value) const;
    int SetLong(const char* section, const char* key, long value) const;
    int SetDouble(const char* section, const char* key, double value) const;

    bool HasEntry(const char* entry) const;
    std::vector<const char*> GetSections() const;
    std::vector<const char*> GetKeys(const char* section) const;

    struct Entry {
        const char* key;
        const char* value;
    };

    std::vector<Entry> GetEntries(const char* section) const;
    void RemoveKey(const char* section, const char* key) const;
    void RemoveSection(const char* section) const;
    bool MoveSection(int old_index, int new_index);
    bool MoveKey(const char * section, const char * key, int new_index);
};
