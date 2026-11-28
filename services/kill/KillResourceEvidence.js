// Identity-correlated read-only capability envelope, not a permission grant.
function decode(output,requestKey) {
    if(typeof output!=="string"||output.length>32768||!requestKey) return null;
    try {
        var reply=JSON.parse(output);
        if(!reply||reply.schema!=="post-apollo-kill-capability-k8c-v1"||reply.state!=="observed"
            ||!reply.target||JSON.stringify([reply.target.pid,reply.target.startTicks,reply.target.comm])!==requestKey
            ||!reply.limits||reply.limits.no_syscall_mutations!==true
            ||reply.limits.host_observation_is_not_authorization!==true) return null;
        var resources=reply.resources;
        if(!resources||!resources.gpu||!resources.network) return null;
        for(var key of ["gpu","network"]) {
            var row=resources[key];
            if(row.actuation!=="not_verified"||row.permission_to_change!=="not_verified"||!row.observation) return null;
        }
        var gpu=resources.gpu.observation,net=resources.network.observation;
        var states=["observed","not_observed","permission_denied","missing","unavailable","oversize"];
        if(states.indexOf(gpu.drm_fdinfo)<0||states.indexOf(net.network_namespace)<0
            ||gpu.per_process_gpu_control!=="not_verified"
            ||net.per_process_bandwidth_control!=="not_verified"
            ||net.per_process_attribution!=="not_verified") return null;
        const result={key:requestKey,gpu:gpu.drm_fdinfo,network:net.network_namespace};
        const group=resources.cpu && resources.cpu.group_scope;
        if (group) result.cpuGroup=decodeCpuGroup(group);
        return result;
    } catch(error) { return null; }
}

// Preserve exact observed local quota, never infer write or ownership authority.
function decodeCpuGroup(g) {
    if (!g || g.scope!=="cgroup" || g.writePermission!=="not_verified"
        || g.ownership!=="not_established" || g.mutationAdmitted!==false) return null;
    if (g.state!=="observed") return {state:"unavailable"};
    if (typeof g.path!=="string" || !g.path.startsWith("/") || g.path.length>4096
        || !Number.isSafeInteger(g.mountId) || g.mountId<=0
        || !/^[0-9]{1,20}$/.test(g.device) || typeof g.device!=="string"
        || !/^[0-9]{1,20}$/.test(g.inode) || typeof g.inode!=="string"
        || !Number.isSafeInteger(g.memberCount) || g.memberCount<1 || g.memberCount>1024
        || !Number.isSafeInteger(g.descendantCount) || g.descendantCount<0) return null;
    const classification=g.path==="/"?"root":g.memberCount!==1||g.descendantCount>0
        ?"shared_or_nested":"single_member_snapshot";
    const value=g.localCpuMax;
    if (g.classification!==classification || !value || !Number.isSafeInteger(value.periodUs)
        || value.periodUs<1000 || value.periodUs>1000000
        || (value.quota!=="max" && (!Number.isSafeInteger(value.quota)||value.quota<1000))) return null;
    return {state:"observed",classification:classification,memberCount:g.memberCount,
        descendantCount:g.descendantCount,localCpuMax:{quota:value.quota,periodUs:value.periodUs},
        ownership:"not_established",mutationAdmitted:false};
}
