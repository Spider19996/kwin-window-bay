/* Presses Ctrl+Shift+<1..9> through KWin, Vivaldi's shortcuts for its workspaces, and nothing else. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <linux/input-event-codes.h>
#include <wayland-client.h>
#include "fake-input.h"

static struct org_kde_kwin_fake_input *input;

static void global(void *data, struct wl_registry *registry, uint32_t name, const char *interface, uint32_t version)
{
    if (!strcmp(interface, org_kde_kwin_fake_input_interface.name) && version >= 4)
        input = wl_registry_bind(registry, name, &org_kde_kwin_fake_input_interface, 4);
}
static void removed(void *data, struct wl_registry *registry, uint32_t name) {}
static const struct wl_registry_listener listener = { global, removed };

static void key(struct wl_display *display, uint32_t code, uint32_t pressed)
{
    org_kde_kwin_fake_input_keyboard_key(input, code, pressed);
    wl_display_roundtrip(display);
    usleep(15000);
}

static void shortcut(struct wl_display *display, char digit)
{
    uint32_t code = KEY_1 + digit - '1';
    key(display, KEY_LEFTCTRL, 1);
    key(display, KEY_LEFTSHIFT, 1);
    key(display, code, 1);
    key(display, code, 0);
    key(display, KEY_LEFTSHIFT, 0);
    key(display, KEY_LEFTCTRL, 0);
}

int main(int argc, char **argv)
{
    const char *digits = argc == 2 ? argv[1] : NULL;
    if (!digits || strlen(digits) > 1 || strspn(digits, "123456789") != strlen(digits)) {
        fprintf(stderr, "usage: windowbay-keys 1..9 (\"\" only checks the permission)\n");
        return 2;
    }
    struct wl_display *display = wl_display_connect(NULL);
    if (!display)
        return 1;
    wl_registry_add_listener(wl_display_get_registry(display), &listener, NULL);
    wl_display_roundtrip(display);
    if (!input) {
        fprintf(stderr, "KWin does not allow this program to press keys\n");
        return 1;
    }
    if (*digits)
        org_kde_kwin_fake_input_authenticate(input, "Window Bay", "Switch the workspace of Vivaldi");
    if (*digits)
        shortcut(display, *digits);
    wl_display_disconnect(display);
    return 0;
}
