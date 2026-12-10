function writeControlClasses(folder, variant)
%writeControlClasses Write the negative control's xvc classes into FOLDER.
%   writeControlClasses(FOLDER, VARIANT) writes +xvc/Shape.m, +xvc/Limits.m
%   and +xvc/Color.m into FOLDER for VARIANT "A" or "B". The two variants
%   differ in shape: Shape's Tag default and B's extra property, Limits.Max,
%   and B's extra Color member. tCrossRelease builds one archive with each.
%
%   The classes are generated at build time, never kept in the repository:
%   two definitions of one class on the MATLAB path (as addpath(genpath(.))
%   in CI makes them) crash MATLAB R2027a with "Class registered but not
%   loaded".

% Copyright 2026 The MathWorks, Inc.

    arguments
        folder (1,1) string
        variant (1,1) string {mustBeMember(variant, ["A", "B"])}
    end
    pkg = fullfile(folder, "+xvc");
    if ~isfolder(pkg)
        mkdir(pkg);
    end
    if variant == "A"
        tag = """a"""; extra = string.empty; limit = "10"; members = "Red, Green";
    else
        tag = """b"""; extra = "        Extra = 1  % Only in variant B: a shape difference"; limit = "20";
        members = "Red, Green, Blue";
    end
    writelines(["classdef Shape"
        "%Shape The negative control's class, variant " + variant + "."
        "    properties"
        extra(:)
        "        Tag = " + tag
        "    end"
        "end"], fullfile(pkg, "Shape.m"));
    writelines(["classdef Limits"
        "%Limits The negative control's constants, variant " + variant + "."
        "    properties (Constant)"
        "        Max = " + limit
        "    end"
        "end"], fullfile(pkg, "Limits.m"));
    writelines(["classdef Color"
        "%Color The negative control's enumeration, variant " + variant + "."
        "    enumeration"
        "        " + members
        "    end"
        "end"], fullfile(pkg, "Color.m"));
end
