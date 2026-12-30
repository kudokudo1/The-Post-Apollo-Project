/* Test-only wlr-virtual-pointer-v1 client (version 1 wire contract).
 * It connects ONLY to the caller's isolated headless compositor, adds one
 * synthetic pointer, moves to a supplied bounded position, clicks, exits.
 * No host input devices, permissions or persistent settings are accessed. */
#include <wayland-client.h>
#include <linux/input-event-codes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <time.h>

static const struct wl_interface pointer_iface;
static const struct wl_interface *create_types[]={&wl_seat_interface,&pointer_iface};
static const struct wl_message manager_methods[]={{"create_virtual_pointer","?on",create_types},{"destroy","",NULL}};
static const struct wl_interface manager_iface={"zwlr_virtual_pointer_manager_v1",1,2,manager_methods,0,NULL};
static const struct wl_message pointer_methods[]={
 {"motion","uff",NULL},{"motion_absolute","uuuuu",NULL},{"button","uuu",NULL},
 {"axis","uuf",NULL},{"frame","",NULL},{"axis_source","u",NULL},
 {"axis_stop","uu",NULL},{"axis_discrete","uufi",NULL},{"destroy","",NULL}};
static const struct wl_interface pointer_iface={"zwlr_virtual_pointer_v1",1,9,pointer_methods,0,NULL};
static struct wl_proxy *manager,*seat;
static void global(void *data,struct wl_registry *r,uint32_t name,const char *interface,uint32_t version){
 (void)data;(void)version;
 if(!strcmp(interface,manager_iface.name))manager=wl_registry_bind(r,name,&manager_iface,1);
 else if(!strcmp(interface,"wl_seat")&&!seat)seat=wl_registry_bind(r,name,&wl_seat_interface,1);
}
static void removed(void *data,struct wl_registry *r,uint32_t name){(void)data;(void)r;(void)name;}
static const struct wl_registry_listener listener={global,removed};
static uint32_t ms(void){struct timespec ts;clock_gettime(CLOCK_MONOTONIC,&ts);return (uint32_t)(ts.tv_sec*1000ull+ts.tv_nsec/1000000);}
static int sync_wait(struct wl_display *d){
 if(wl_display_roundtrip(d)<0)return 0;usleep(200000);return 1;
}
int main(int argc,char **argv){
 if(argc!=5)return 2;
 uint32_t x=(uint32_t)strtoul(argv[1],NULL,10),y=(uint32_t)strtoul(argv[2],NULL,10),
 w=(uint32_t)strtoul(argv[3],NULL,10),h=(uint32_t)strtoul(argv[4],NULL,10);
 if(!w||!h||x>=w||y>=h||w>10000||h>10000)return 2;
 struct wl_display *d=wl_display_connect(NULL);if(!d)return 3;
 struct wl_registry *r=wl_display_get_registry(d);wl_registry_add_listener(r,&listener,NULL);
 if(wl_display_roundtrip(d)<0||!manager||!seat)return 4;
 struct wl_proxy *p=wl_proxy_marshal_flags(manager,0,&pointer_iface,1,0,seat,NULL);
 if(!p||!sync_wait(d))return 5;
 wl_proxy_marshal_flags(p,1,NULL,1,0,ms(),x,y,w,h);
 wl_proxy_marshal_flags(p,4,NULL,1,0);
 if(!sync_wait(d))return 6;
 wl_proxy_marshal_flags(p,2,NULL,1,0,ms(),BTN_LEFT,1u);
 wl_proxy_marshal_flags(p,4,NULL,1,0);
 if(!sync_wait(d))return 7;
 wl_proxy_marshal_flags(p,2,NULL,1,0,ms(),BTN_LEFT,0u);
 wl_proxy_marshal_flags(p,4,NULL,1,0);
 if(!sync_wait(d))return 8;
 wl_proxy_marshal_flags(p,8,NULL,1,WL_MARSHAL_FLAG_DESTROY);
 wl_display_roundtrip(d);wl_display_disconnect(d);return 0;
}
