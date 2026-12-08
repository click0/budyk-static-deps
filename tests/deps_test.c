/* SPDX-License-Identifier: BSD-3-Clause */
/*
 * Links the three archives statically and uses each: libyaml parses a
 * document, Lua runs a chunk with its string and math libraries, Argon2
 * gives the known answers (Argon2i: its README's example; Argon2id: the
 * same input, as Debian's argon2(1) computes it) and verifies.
 *
 * EXPECT_YAML_VERSION and EXPECT_LUA_RELEASE come from deps.txt
 * (tests/build-test.sh): the archives must be the versions pinned there.
 */
#include <stdio.h>
#include <string.h>

#include <yaml.h>

#include <lauxlib.h>
#include <lua.h>
#include <lualib.h>

#include <argon2.h>

static int failures;

static void check(int ok, const char *what)
{
    printf("%s %s\n", ok ? "ok  " : "FAIL", what);
    if (!ok)
        failures++;
}

static void test_yaml(void)
{
    static const char doc[] = "a: [1, 2]\nb: text\n";
    yaml_parser_t parser;
    yaml_event_t event;
    int scalars = 0, done = 0, ok = 1;

    check(strcmp(yaml_get_version_string(), EXPECT_YAML_VERSION) == 0,
          "libyaml is " EXPECT_YAML_VERSION);
    if (!yaml_parser_initialize(&parser)) {
        check(0, "yaml_parser_initialize");
        return;
    }
    yaml_parser_set_input_string(&parser, (const unsigned char *)doc, sizeof doc - 1);
    while (!done) {
        if (!yaml_parser_parse(&parser, &event)) {
            ok = 0;
            break;
        }
        if (event.type == YAML_SCALAR_EVENT)
            scalars++;
        done = event.type == YAML_STREAM_END_EVENT;
        yaml_event_delete(&event);
    }
    yaml_parser_delete(&parser);
    check(ok && scalars == 5, "libyaml parses a mapping with a list in it (5 scalars)");
}

static void test_lua(void)
{
    lua_State *L = luaL_newstate();
    const char *s;

    check(strcmp(LUA_RELEASE, EXPECT_LUA_RELEASE) == 0, "Lua's headers are " EXPECT_LUA_RELEASE);
    if (L == NULL) {
        check(0, "luaL_newstate");
        return;
    }
    luaL_openlibs(L);
    check(lua_version(L) == LUA_VERSION_NUM, "the Lua library is its headers' version");
    if (luaL_dostring(L, "return string.format('%s %d %.3f', _VERSION, 6 * 7, math.sqrt(2))") != LUA_OK) {
        check(0, lua_tostring(L, -1));
        lua_close(L);
        return;
    }
    s = lua_tostring(L, -1);
    check(s != NULL && strcmp(s, "Lua 5.4 42 1.414") == 0, "Lua runs a chunk (string.format, math.sqrt)");
    lua_close(L);
}

static void test_argon2(void)
{
    char enc[128];
    int rc;

    rc = argon2i_hash_encoded(2, 1u << 16, 4, "password", 8, "somesalt", 8, 24, enc, sizeof enc);
    check(rc == ARGON2_OK &&
              strcmp(enc, "$argon2i$v=19$m=65536,t=2,p=4$c29tZXNhbHQ$RdescudvJCsgt3ub+b+dWRWJTmaaJObG") == 0,
          "Argon2i: the known answer");
    rc = argon2id_hash_encoded(2, 1u << 16, 4, "password", 8, "somesalt", 8, 24, enc, sizeof enc);
    check(rc == ARGON2_OK &&
              strcmp(enc, "$argon2id$v=19$m=65536,t=2,p=4$c29tZXNhbHQ$F1jG2CV3/Nr+yRuIsPKw0J9r4s7cJHBU") == 0,
          "Argon2id: the known answer");
    check(argon2id_verify(enc, "password", 8) == ARGON2_OK &&
              argon2id_verify(enc, "passwore", 8) == ARGON2_VERIFY_MISMATCH,
          "Argon2id verifies the password and refuses another");
}

int main(void)
{
    test_yaml();
    test_lua();
    test_argon2();
    printf("%s\n", failures ? "FAILED" : "all passed");
    return failures != 0;
}
