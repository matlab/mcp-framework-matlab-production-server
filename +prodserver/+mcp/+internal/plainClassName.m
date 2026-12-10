function [plain, release] = plainClassName(names)
%plainClassName The plain names of classes a renamed release moved.
%   [PLAIN, RELEASE] = plainClassName(NAMES) takes each dotted class name in
%   NAMES back to the name it has in a plain-named copy, the inverse of
%   releaseNamespace: "prodserver.mcp.internal.r1_7_1.a.B" is
%   "prodserver.mcp.a.B", of release "1.7.1". A name in no
%   release's namespace is its own plain name, and its RELEASE is missing.
%   PLAIN and RELEASE have NAMES' size.

% Copyright 2026 The MathWorks, Inc.

    arguments
        names string
    end
    [prefix, anyRelease] = prodserver.mcp.internal.releaseNamespace();
    root = prodserver.mcp.internal.releaseNamespace(Form="root");
    plain = names;
    release = repmat(string(missing), size(names));
    for k = 1:numel(names)
        ns = extract(names(k), textBoundary("start") + anyRelease + ("." | textBoundary("end")));
        if isempty(ns)
            continue
        end
        ns = strip(ns, "right", ".");
        release(k) = replace(extractAfter(ns, prefix), "_", ".");
        rest = extractAfter(names(k), strlength(ns));
        plain(k) = root + rest;
    end
end
