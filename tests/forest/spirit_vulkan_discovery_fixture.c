/* Offline fixture only. Never links or calls a real Vulkan driver. */
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <vulkan/vulkan.h>

static unsigned enumerations;
static int scenario(const char *s) {
    const char *v=getenv("SPIRIT_VK_FIXTURE");
    return v != NULL && strcmp(v,s)==0;
}
static VkPhysicalDevice device(void) {
    return (VkPhysicalDevice)(uintptr_t)2u;
}
VKAPI_ATTR VkResult VKAPI_CALL vkCreateInstance(
    const VkInstanceCreateInfo *info, const VkAllocationCallbacks *allocator,
    VkInstance *instance) {
    (void)allocator;
    if (scenario("create-failure") || info->pApplicationInfo->apiVersion != VK_API_VERSION_1_2)
        return VK_ERROR_INITIALIZATION_FAILED;
    *instance=(VkInstance)(uintptr_t)1u;
    return VK_SUCCESS;
}
VKAPI_ATTR void VKAPI_CALL vkDestroyInstance(
    VkInstance instance, const VkAllocationCallbacks *allocator) {
    (void)instance; (void)allocator;
}
VKAPI_ATTR VkResult VKAPI_CALL vkEnumeratePhysicalDevices(
    VkInstance instance, uint32_t *count, VkPhysicalDevice *devices) {
    (void)instance;
    ++enumerations;
    if (!devices) {
        *count=scenario("zero")?0u:scenario("multiple")?2u:1u;
        return VK_SUCCESS;
    }
    if (scenario("incomplete"))
        return VK_INCOMPLETE;
    *count=1u;
    *devices=(scenario("changed") && enumerations>2u)
        ?(VkPhysicalDevice)(uintptr_t)3u:device();
    return VK_SUCCESS;
}
VKAPI_ATTR void VKAPI_CALL vkGetPhysicalDeviceProperties(
    VkPhysicalDevice dev, VkPhysicalDeviceProperties *props) {
    (void)dev;
    memset(props,0,sizeof(*props));
    props->apiVersion=scenario("old-api")?VK_API_VERSION_1_1:VK_API_VERSION_1_2;
    props->vendorID=scenario("foreign-vendor")?0x10deu:0x1002u;
    props->deviceID=1u;
    props->deviceType=scenario("software")?VK_PHYSICAL_DEVICE_TYPE_CPU:
        VK_PHYSICAL_DEVICE_TYPE_DISCRETE_GPU;
}
VKAPI_ATTR VkResult VKAPI_CALL vkEnumerateDeviceExtensionProperties(
    VkPhysicalDevice dev,const char *layer,uint32_t *count,VkExtensionProperties *ext) {
    (void)dev;(void)layer;
    if (!ext) {
        *count=scenario("many-extensions")?513u:scenario("duplicate")?2u:1u;
        return VK_SUCCESS;
    }
    if (scenario("extension-incomplete"))
        return VK_INCOMPLETE;
    for (uint32_t i=0;i<*count;++i) {
        strcpy(ext[i].extensionName,scenario("missing-extension")?"VK_FAKE":
            VK_EXT_PHYSICAL_DEVICE_DRM_EXTENSION_NAME);
        ext[i].specVersion=1u;
    }
    return VK_SUCCESS;
}
VKAPI_ATTR void VKAPI_CALL vkGetPhysicalDeviceProperties2(
    VkPhysicalDevice dev,VkPhysicalDeviceProperties2 *props) {
    vkGetPhysicalDeviceProperties(dev,&props->properties);
    VkPhysicalDeviceDriverProperties *driver=props->pNext;
    VkPhysicalDeviceDrmPropertiesEXT *drm=driver->pNext;
    driver->driverID=scenario("wrong-driver")?VK_DRIVER_ID_AMD_PROPRIETARY:
        VK_DRIVER_ID_MESA_RADV;
    drm->hasRender=scenario("no-render")?VK_FALSE:VK_TRUE;
    drm->renderMajor=scenario("wrong-major")?225:226;
    drm->renderMinor=scenario("wrong-minor")?129:128;
    if (scenario("changed-properties")) props->properties.deviceID=2u;
}
