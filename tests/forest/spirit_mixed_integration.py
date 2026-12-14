"""Combined Spirit mixed-profile entry points, development only.

Runtime owns all original handles, source staging, privilege drop,
deadlines, execution and admission. These calls neither grant execution
nor modify resources. Existing CPU-only First Light remains separate.
"""
import h14d_gated_isolation as isolation
import spirit_envelope_s4 as envelope
import spirit_selected_render_s1 as render
import spirit_vulkan_inputs_s2 as vulkan
from h14d_resource_witness import require


def verify_mixed_prefix(resource, *, original_attempt, original, trial,
                        parent_sample, baseline, outer_sample, inner_sample,
                        pin, uid, gid, host_net_fd, host_mount_fd, root_fd,
                        runtime_fd, models_fd, source_fd):
    """Read the actual original prefix before Runtime release.

    All supplied handles/samples must be independently retained by the
    trusted supervisor; no client-selected paths or execution authority.
    """
    require(type(resource) is envelope.Envelope and
            resource.selected_device is not None and
            type(pin) is render.RenderNodePin and
            pin.original == resource.selected_device,
            "SPIRIT_MIXED_PROFILE")
    isolation.verify_gated_isolation(original, uid=uid, gid=gid,
                                      host_net_fd=host_net_fd)
    isolation.verify_immutable_inputs(
        original, host_mount_fd=host_mount_fd, runtime_fd=runtime_fd,
        models_fd=models_fd, source_fd=source_fd, uid=uid, gid=gid,
        runtime_path="/run/forest-first-light/runtime",
        models_path="/run/forest-first-light/models")
    isolation.verify_selected_render_root(
        original, root_fd=root_fd, host_mount_fd=host_mount_fd,
        runtime_fd=runtime_fd, models_fd=models_fd, source_fd=source_fd,
        uid=uid, gid=gid, render_pin=pin)
    result = envelope.verify_prefix(
        resource, original_attempt=original_attempt, original=original,
        trial=trial, parent_sample=parent_sample, baseline=baseline,
        outer_sample=outer_sample, inner_sample=inner_sample, pin=pin)
    require(result["device_status"] == "SELECTED_RENDER_POLICY_OBSERVED"
            and result["permission_granted"] is False,
            "SPIRIT_MIXED_PREFIX")
    isolation._live(original)
    return result


def verify_mixed_payload_inputs(files, *, actual_environment,
                                original_cpu_environment, uid, gid,
                                render_minor, original_node, deadline_ns):
    """Inside original dedicated payload, before approved native discovery.

    This is only the input/DAC preflight. Runtime must bind output to the
    original attempt and independently verify the actual executed environment,
    reviewed native probe binary, loaded libraries and process restrictions.
    """
    vulkan._deadline(deadline_ns)
    vulkan.verify_provider_environment(actual_environment, original_cpu_environment)
    vulkan.verify_staged_bundle(files, deadline_ns=deadline_ns)
    vulkan.verify_device_dac(uid=uid, gid=gid, render_minor=render_minor,
                             original_node=original_node)
    vulkan._deadline(deadline_ns)
