local versionFileUrl = "https://github.com/ajmax547/ajm_version/raw/refs/heads/main/[scriptname]"

local function ParseVersion(version)
    local major, minor, patch = version:match("^(%d+)%.(%d+)%.(%d+)$")
    if not major then
        return nil
    end

    return tonumber(major), tonumber(minor), tonumber(patch)
end

local function IsNewerVersion(remoteVersion, localVersion)
    local remoteMajor, remoteMinor, remotePatch = ParseVersion(remoteVersion)
    local localMajor, localMinor, localPatch = ParseVersion(localVersion)
    if not remoteMajor or not localMajor then
        return false
    end

    if remoteMajor ~= localMajor then
        return remoteMajor > localMajor
    elseif remoteMinor ~= localMinor then
        return remoteMinor > localMinor
    end

    return remotePatch > localPatch
end

local function ParseVersionFile(body)
    local version
    local changes = {}

    for line in body:gmatch("[^\r\n]+") do
        local key, value = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
        if key == "version" then
            version = value
        elseif key == "change" or key == "changes" then
            if value ~= "" then
                changes[#changes + 1] = value
            end
        elseif line:match("^%s*%-%s+") then
            changes[#changes + 1] = line:gsub("^%s*%-%s+", "")
        else
            local lineVersion, description = line:match("^%s*(%d+%.%d+%.%d+)%s*(.*)$")
            if lineVersion then
                version = lineVersion
                description = description:gsub("^[-:]%s*", ""):gsub("%s+$", "")
                if description ~= "" then
                    changes[#changes + 1] = description
                end
            end
        end
    end

    return version, changes
end

CreateThread(function()
    local resourceName = GetCurrentResourceName()
    local localVersion = GetResourceMetadata(resourceName, "version", 0)
    if not localVersion or localVersion == "" then
        print(("^1[%s] Version check skipped: version is missing from fxmanifest.lua.^0"):format(resourceName))
        return
    end

    PerformHttpRequest(versionFileUrl, function(statusCode, body)
        if statusCode ~= 200 or not body or body == "" then
            print(("^3[%s] Version check failed (HTTP %s).^0"):format(resourceName, tostring(statusCode)))
            return
        end

        local latestVersion, changes = ParseVersionFile(body)
        if not latestVersion or not ParseVersion(latestVersion) then
            print(("^3[%s] Version check failed: ajm_version has an invalid format.^0"):format(resourceName))
            return
        end

        if IsNewerVersion(latestVersion, localVersion) then
            print(("^3[%s] Update available: %s (installed: %s).^0"):format(resourceName, latestVersion, localVersion))
            if #changes > 0 then
                print(("^3[%s] Changes in %s:^0"):format(resourceName, latestVersion))
                for _, change in ipairs(changes) do
                    print(("^3  - %s^0"):format(change))
                end
            end
        else
            print(("^2[%s] Up to date (installed: %s, GitHub: %s).^0"):format(resourceName, localVersion, latestVersion))
        end
    end, "GET")
end)
