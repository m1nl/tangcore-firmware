#include <assert.h>
#include <stdint.h>
#include <stdio.h>

static uint32_t reg_joystick;
static int visible, active, backups;
static void overlay(int on) { visible = on; }
static int overlay_status(void) { return visible; }
static void cursor(int x, int y) {}
static void print(const char *s) {}
static void delay(int ms) {}
void backup_process(void) { backups++; }

#include "joy_under_test.h"

enum { B = 1, SELECT = 4, START = 8, DOWN = 0x20, RIGHT = 0x80 };

static int poll(int pad1, int pad2, int hotkey) {
    reg_joystick = pad1 | ((uint32_t)pad2 << 16);
    int before = backups;
    int result = joy_choice(2, 4, &active, hotkey);
    assert(backups == before + 1);
    return result;
}

int main(void) {
    int key = SELECT | RIGHT;
    assert(poll(SELECT, 0, key) == 0 && !visible);
    assert(poll(key, 0, key) == 0 && visible);
    assert(poll(key, 0, key) == 0 && visible);
    assert(poll(RIGHT, 0, key) == 0);
    assert(poll(0, 0, key) == 0);
    assert(poll(RIGHT, 0, key) == 2);
    assert(poll(0, 0, key) == 0);

    assert(poll(SELECT | DOWN, 0, key) == 0 && active == 0);
    assert(poll(DOWN, 0, key) == 0 && active == 0);
    assert(poll(0, 0, key) == 0);

    // Closing also consumes the entire gesture, even if Right is pressed again.
    assert(poll(key, 0, key) == 0 && !visible);
    assert(poll(SELECT, 0, key) == 0);
    assert(poll(key, 0, key) == 0 && !visible);
    assert(poll(0, 0, key) == 0);

    key = SELECT | START;
    assert(poll(0, key, key) == 0 && visible);
    assert(poll(DOWN, SELECT, key) == 0 && active == 0);
    assert(poll(B, 0, key) == 0);
    assert(poll(0, 0, key) == 0);
    assert(poll(B, 0, key) == 1);
    puts("PASS: OSD hotkeys wait for both controllers to release");
}
