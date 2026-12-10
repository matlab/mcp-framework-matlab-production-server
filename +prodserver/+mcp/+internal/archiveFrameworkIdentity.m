function [identity, isMCP] = archiveFrameworkIdentity(ctf)
%archiveFrameworkIdentity The framework identity a .ctf file was made with, as
%build recorded it (deployedFrameworkIdentity), read from the file before
%it's deployed.
%   [ID, ISMCP] = archiveFrameworkIdentity(CTF): ID is the release ("1.7.1")
%   or "dev-<hash>" saved in the archive's definition file, which mcc
%   doesn't encrypt. ISMCP is true when the archive has a definition file:
%   it's an MCP archive. ID is missing when it has none, or has one
%   without the identity (an MCP archive built before 1.7.1), or the file
%   can't be read.
%
%   The definition file's entry in the archive is named for the folder it
%   was built in, and the extractor takes only exact names, so the archive's
%   zip directory says which entry to extract.
%
%   An entry whose name would leave the extraction folder (".."; a zip
%   slip) is never extracted: ID is missing, as for an unreadable file.

% Copyright 2026 The MathWorks, Inc.

    arguments
        ctf (1,1) string
    end

    identity = string(missing);
    names = prodserver.mcp.internal.zipEntries(ctf);
    entry = names(startsWith(names, "fsroot/") & ...
        endsWith(names, "/" + prodserver.mcp.internal.r1_7_1.MCPConstants.DefinitionFile));
    isMCP = ~isempty(entry);
    if ~isscalar(entry) || ~prodserver.mcp.internal.isSafeZipEntry(entry)
        return
    end
    out = string(tempname);
    mkdir(out);
    cleanup = onCleanup(@() rmdir(out, "s"));
    try
        % Not extractArchive by one name: R2025b has it under another
        % (extractZipEntry), and an undefined function caught here would
        % report every archive as built before 1.7.1.
        prodserver.mcp.internal.extractZipEntry(ctf, out, entry);
    catch
        return   % not a zip file: no identity to report
    end
    [~, variable] = prodserver.mcp.internal.deployedFrameworkIdentity();
    identity = prodserver.mcp.internal.savedFrameworkIdentity(fullfile(out, entry), variable);
end
