/* Spirit S2: explicit selected AMD Vulkan discovery candidate.
 * Run ONLY inside separately approved isolated original, with reviewed
 * loader/ICD, environment, device policy and deadline. vkCreateInstance
 * and enumeration may open driver/device resources. No logical device,
 * queue, allocation, shader, inference, fallback, or authorization.
 * A successful probe does not prove Ollama offload or containment.
 */
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <vulkan/vulkan.h>

#define MAX_EXTENSIONS 512u

static int minor_arg(const char *s, uint32_t *out)
{
    if (strlen(s) != 3u)
        return 0;
    for (size_t i = 0; i < 3u; ++i)
        if (s[i] < '0' || s[i] > '9')
            return 0;
    uint32_t n = (uint32_t)(s[0]-'0')*100u +
                 (uint32_t)(s[1]-'0')*10u + (uint32_t)(s[2]-'0');
    if (n < 128u || n > 255u)
        return 0;
    *out = n;
    return 1;
}

static int selected(VkInstance instance, uint32_t minor)
{
    VkPhysicalDevice device = VK_NULL_HANDLE;
    uint32_t count = 0;
    if (vkEnumeratePhysicalDevices(instance, &count, NULL) != VK_SUCCESS ||
        count != 1u ||
        vkEnumeratePhysicalDevices(instance, &count, &device) != VK_SUCCESS ||
        count != 1u || device == VK_NULL_HANDLE)
        return 0;

    VkPhysicalDeviceProperties base = {0};
    vkGetPhysicalDeviceProperties(device, &base);
    if (base.apiVersion < VK_API_VERSION_1_2 || base.vendorID != 0x1002u ||
        (base.deviceType != VK_PHYSICAL_DEVICE_TYPE_DISCRETE_GPU &&
         base.deviceType != VK_PHYSICAL_DEVICE_TYPE_INTEGRATED_GPU))
        return 0;

    VkExtensionProperties extensions[MAX_EXTENSIONS] = {0};
    count = 0;
    if (vkEnumerateDeviceExtensionProperties(device, NULL, &count, NULL) != VK_SUCCESS ||
        count == 0u || count > MAX_EXTENSIONS)
        return 0;
    uint32_t capacity = count;
    if (vkEnumerateDeviceExtensionProperties(device, NULL, &count, extensions) != VK_SUCCESS ||
        count != capacity)
        return 0;
    uint32_t matches = 0;
    for (uint32_t i = 0; i < count; ++i)
        if (strncmp(extensions[i].extensionName,
                    VK_EXT_PHYSICAL_DEVICE_DRM_EXTENSION_NAME,
                    VK_MAX_EXTENSION_NAME_SIZE) == 0)
            ++matches;
    if (matches != 1u)
        return 0;

    VkPhysicalDeviceDrmPropertiesEXT drm = {
        .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_DRM_PROPERTIES_EXT
    };
    VkPhysicalDeviceDriverProperties driver = {
        .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_DRIVER_PROPERTIES,
        .pNext = &drm
    };
    VkPhysicalDeviceProperties2 props = {
        .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PROPERTIES_2,
        .pNext = &driver
    };
    vkGetPhysicalDeviceProperties2(device, &props);
    if (props.properties.vendorID != base.vendorID ||
        props.properties.deviceType != base.deviceType ||
        props.properties.apiVersion != base.apiVersion ||
        props.properties.deviceID != base.deviceID ||
        driver.driverID != VK_DRIVER_ID_MESA_RADV ||
        drm.hasRender != VK_TRUE || drm.renderMajor != 226 ||
        drm.renderMinor != (int64_t)minor)
        return 0;

    /* Refuse a changed/incomplete enumeration at the end, no substitution. */
    VkPhysicalDevice again = VK_NULL_HANDLE;
    count = 1;
    return vkEnumeratePhysicalDevices(instance, &count, &again) == VK_SUCCESS &&
           count == 1u && again == device;
}

int main(int argc, char **argv)
{
    uint32_t minor;
    if (argc != 2 || !minor_arg(argv[1], &minor)) {
        puts("SPIRIT_VULKAN_DISCOVERY_HOLD");
        return 2;
    }
    VkApplicationInfo app = {
        .sType = VK_STRUCTURE_TYPE_APPLICATION_INFO,
        .pApplicationName = "forest-spirit-selected-device",
        .apiVersion = VK_API_VERSION_1_2
    };
    VkInstanceCreateInfo create = {
        .sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO,
        .pApplicationInfo = &app
    };
    VkInstance instance = VK_NULL_HANDLE;
    if (vkCreateInstance(&create, NULL, &instance) != VK_SUCCESS ||
        instance == VK_NULL_HANDLE) {
        puts("SPIRIT_VULKAN_DISCOVERY_HOLD");
        return 2;
    }
    int ok = selected(instance, minor);
    vkDestroyInstance(instance, NULL);
    puts(ok ? "SPIRIT_VULKAN_SELECTED_DEVICE_OBSERVED" : "SPIRIT_VULKAN_DISCOVERY_HOLD");
    return ok ? 0 : 2;
}
