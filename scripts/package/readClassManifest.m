function [classes, kinds, whys] = readClassManifest(file)
%readClassManifest The classes of the class manifest, and how each is
%treated.
%   [CLASSES, KINDS] = readClassManifest(FILE) reads the manifest FILE
%   (classManifest.json) and returns, as string rows, each class's name and
%   its kind: "rename", "desktop" or "test". renameClasses, checkArchive and
%   tClassManifest share it, so the manifest has one reader.
%
%   [CLASSES, KINDS, WHYS] = readClassManifest(FILE) also returns each
%   entry's reason, its "why", or "" for an entry that gives none.
%
%   jsondecode makes the entries a struct array when they all have the same
%   fields and a cell array when some have a "why" and some don't; both
%   decode the same here.

% Copyright 2026 The MathWorks, Inc.

    arguments
        file (1,1) string {mustBeFile}
    end
    m = jsondecode(fileread(file, Encoding="UTF-8"));
    entries = m.classes;
    if ~iscell(entries)
        entries = num2cell(entries);
    end
    classes = reshape(string(cellfun(@(e) e.class, entries, UniformOutput=false)), 1, []);
    kinds = reshape(string(cellfun(@(e) e.kind, entries, UniformOutput=false)), 1, []);
    whys = reshape(string(cellfun(@whyOf, entries, UniformOutput=false)), 1, []);
end


function why = whyOf(entry)
    why = "";
    if isfield(entry, "why")
        why = string(entry.why);
    end
end
