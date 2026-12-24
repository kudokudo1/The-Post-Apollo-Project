#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "hdmi-switch-pointer.h"
static struct zwlr_virtual_pointer_manager_v1 *manager;
static void bind(void *data,struct wl_registry *registry,uint32_t name,const char *interface,uint32_t version) {
 if (!strcmp(interface,"zwlr_virtual_pointer_manager_v1"))
    manager=wl_registry_bind(registry,name,&zwlr_virtual_pointer_manager_v1_interface,1);
}
static void removed(void *data,struct wl_registry *registry,uint32_t n){}
static const struct wl_registry_listener listener={bind,removed};
int main(int argc,char **argv) {
 if(argc!=3)return 2;
 struct wl_display *display=wl_display_connect(NULL); if(!display)return 3;
 struct wl_registry *registry=wl_display_get_registry(display);
 wl_registry_add_listener(registry,&listener,0); wl_display_roundtrip(display);
 if(!manager)return 4;
 struct zwlr_virtual_pointer_v1 *pointer=zwlr_virtual_pointer_manager_v1_create_virtual_pointer(manager,NULL);
 wl_display_roundtrip(display); usleep(150000);
 zwlr_virtual_pointer_v1_motion_absolute(pointer,1,atoi(argv[1]),atoi(argv[2]),1000,800);
 zwlr_virtual_pointer_v1_frame(pointer); wl_display_roundtrip(display); usleep(150000);
 zwlr_virtual_pointer_v1_button(pointer,2,272,1); zwlr_virtual_pointer_v1_frame(pointer);
 wl_display_roundtrip(display); usleep(100000);
 zwlr_virtual_pointer_v1_button(pointer,3,272,0); zwlr_virtual_pointer_v1_frame(pointer);
 wl_display_roundtrip(display); usleep(100000);
 wl_display_disconnect(display);return 0;
}
