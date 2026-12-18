#pragma once

#include <lua.hpp>
#include <stack>
#include <limits>
#include <string>
#include <set>

namespace lni {
    inline void copytable(lua_State* L, int src, int dst) {
        src = lua_absindex(L, src);
        dst = lua_absindex(L, dst);
        lua_pushnil(L);
        while (lua_next(L, src)) {
            lua_pushvalue(L, -2);
            lua_insert(L, -2);
            lua_rawset(L, dst);
        }
    }

    struct handler {
        lua_State* L;
        int t_root = 0;
        int t_default = 0;
        bool split = false;
        std::stack<unsigned int> levels;
        std::string current_section_name;
        unsigned int current_section_level = 0;
        std::string split_section_name;
        unsigned int split_section_level = 0;
        bool split_section_active = false;
        bool has_root_section = false;
        std::set<const void*> split_arrays;

        handler(lua_State* L)
            : L(L)
        {}

        void accept_boolean(bool b) {
            lua_pushboolean(L, b ? 1 : 0);
        }
        void accept_nil() {
            lua_pushnil(L);
        }
        void accept_integer(int64_t i) {
            lua_pushinteger(L, i);
        }
        void accept_double(double d) {
            lua_pushnumber(L, d);
        }
        size_t accept_number(const char* str, size_t len) {
            if (len > 200) {
                return 0;
            }
            char tmp[200 + 1];
            memcpy(tmp, str, len);
            tmp[len] = 0;
            return lua_stringtonumber(L, tmp);
        }
        void accept_string(const char* str, size_t len) {
            lua_pushlstring(L, str, len);
        }
        void accept_table(int& ary) {
            lua_newtable(L);
            ary = 1;
        }
        void accept_table_hash() {
            lua_rawset(L, -3);
        }
        void accept_table_array(int& ary) {
            lua_rawseti(L, -2, ary++);
        }
        void accept_set() {
            lua_settable(L, -3);
        }
        void accept_object() {
            lua_pop(L, 1);
        }
        template <class ... Args>
        void accept_error(int line, const char* fmt, const Args& ... args) {
            lua_pushinteger(L, line);
            lua_pushfstring(L, fmt, args...);
        }
        void accept_root() {
            // env
            // root
            // default
            t_default = lua_gettop(L);
            t_root = t_default - 1;
            lua_pushvalue(L, t_root);
            levels.push(0);
        }
        // 把 [root] 节的临时表合并到结果根表；重复 [root] 也按经典语义合并。
        void merge_root_section() {
            lua_pushliteral(L, "\1lni.root");
            lua_rawget(L, t_root);
            if (lua_istable(L, -1)) {
                copytable(L, -1, t_root);
            }
            lua_pop(L, 1);
            lua_pushliteral(L, "\1lni.root");
            lua_pushnil(L);
            lua_rawset(L, t_root);
        }
        void accept_root_end() {
            accept_split_end();
            if (has_root_section) {
                merge_root_section();
            }
            split_section_active = false;
            for (;!levels.empty();) {
                lua_pop(L, 1);
                levels.pop();
            }
        }
        bool accept_internal_section() {
            split_section_active = false;
            const char* name = luaL_checkstring(L, -1);
            if (0 == strcmp(name, "default")) {
                lua_pop(L, 1);
                lua_pushvalue(L, t_default);
                lua_pushvalue(L, -1);
                levels.push(std::numeric_limits<unsigned int>::max());
                return true;
            }
            return false;
        }
        void accept_split_end() {
            if (split) {
                lua_pop(L, 1);
                split = false;
            }
        }
        void accept_section_sub() {
            lua_pushvalue(L, -1);
        }
        bool accept_section(unsigned int level, unsigned int& last, bool is_split) {
            split_section_active = false;
            if (lua_type(L, -1) == LUA_TSTRING) {
                current_section_name = lua_tostring(L, -1);
            }
            else {
                current_section_name.clear();
            }
            current_section_level = level;
            // 兼容旧版 LNI：顶层 [root] 是根对象本身，字段提升到结果根表。
            if (!is_split && level == 1 && current_section_name == "root") {
                has_root_section = true;
                lua_pop(L, 1);
                lua_pushliteral(L, "\1lni.root");
                // 上次 [root] 的字段先落回根表，再开始本次的临时表。
                merge_root_section();
            }
            for (;;) {
                if (level <= levels.top()) {
                    lua_remove(L, -2);
                    levels.pop();
                    continue;
                }
                if (level > levels.top() + 1) {
                    last = levels.top();
                    return false;
                }
                levels.push(level);
                break;
            }
            lua_Integer old_ref = LUA_NOREF;
            if (is_split) {
                // 重复的 [[section]] 数组可能被其他节隔开；若目标已是我们建过的
                // split 数组，就把旧元素搬到新数组里，再交给 accept_split 追加。
                lua_pushvalue(L, -1);
                lua_gettable(L, -3);
                if (lua_istable(L, -1)
                    && split_arrays.count(lua_topointer(L, -1))) {
                    old_ref = luaL_ref(L, LUA_REGISTRYINDEX);
                }
                else {
                    lua_pop(L, 1);
                }
            }
            lua_newtable(L);
            lua_pushvalue(L, -1);
            lua_insert(L, -3);
            lua_settable(L, -4);
            lua_pushvalue(L, -1);
            if (is_split) {
                int new_idx = lua_gettop(L);
                if (old_ref != LUA_NOREF) {
                    lua_rawgeti(L, LUA_REGISTRYINDEX, old_ref);
                    int old_idx = lua_gettop(L);
                    lua_Integer n = luaL_len(L, old_idx);
                    for (lua_Integer i = 1; i <= n; i++) {
                        lua_rawgeti(L, old_idx, i);
                        lua_rawseti(L, new_idx, i);
                    }
                    lua_pop(L, 1);
                    luaL_unref(L, LUA_REGISTRYINDEX, old_ref);
                }
                split_arrays.insert(lua_topointer(L, new_idx));
            }
            return true;
        }
        // 兼容旧版 LNI：重复的 [[section]] 头是同一数组的下一个元素，
        // 而不是覆盖前一个数组。调用前 parser 已 accept_split_end() 且 key 在栈顶。
        bool accept_repeated_split(unsigned int level) {
            if (!split_section_active || split_section_level != level) return false;
            if (lua_type(L, -1) != LUA_TSTRING) return false;
            size_t len = 0;
            const char* name = lua_tolstring(L, -1, &len);
            if (!name || split_section_name.size() != len
                || split_section_name.compare(0, len, name, len) != 0) {
                return false;
            }
            lua_pop(L, 1);
            return true;
        }
        void accept_section_child() {
            lua_pushvalue(L, -1);
            if (lua_gettable(L, -3) != LUA_TTABLE) {
                lua_pop(L, 1);
                lua_newtable(L);
                lua_pushvalue(L, -1);
                lua_insert(L, -3);
                lua_settable(L, -4);
            }
            else {
                lua_remove(L, -2);
            }
            lua_remove(L, -2);
        }
        void accept_section_inherited() {
            lua_pushvalue(L, -1);
            if (LUA_TTABLE != lua_gettable(L, t_root)) {
                lua_pop(L, 1);
                lua_newtable(L);
                lua_pushvalue(L, -1);
                lua_insert(L, -3);
                lua_settable(L, t_root);
            }
            else {
                lua_remove(L, -2);
            }
        }
        void accept_section_end(bool inherited, bool top) {
            if (inherited) {
                copytable(L, -1, -2);
                lua_pop(L, 1);
            }
            else if (top) {
                copytable(L, t_default, -1);
            }
        }
        void accept_split() {
            if (split) {
                lua_pop(L, 1);
            }
            split = true;
            lua_Integer n = luaL_len(L, -1);
            lua_newtable(L);
            lua_pushvalue(L, -1);
            lua_seti(L, -3, n + 1);
            split_section_active = true;
            split_section_level = current_section_level;
            split_section_name = current_section_name;
        }
    };
}
