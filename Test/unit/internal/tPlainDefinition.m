classdef tPlainDefinition < matlab.unittest.TestCase
%tPlainDefinition prodserver.mcp.internal.plainDefinition, which keeps
%values of framework classes out of the files build saves (MV-23).

% Copyright 2026 The MathWorks, Inc.

    methods (Test)

        function plainDataIsUnchanged(test)
            x = struct("a", "text", "b", 1:3, "c", {{'chars', true, {}}}, ...
                "d", struct("e", strings(0, 1)));
            [y, converted, others] = prodserver.mcp.internal.plainDefinition(x);
            test.verifyEqual(y, x);
            test.verifyEmpty(converted);
            test.verifyEmpty(others);
        end

        function anEnumerationBecomesItsMembersNames(test)
            import prodserver.mcp.internal.r1_7_1.internal.ParameterKind
            x.signatures.t.input.kind = [ParameterKind.Required, ParameterKind.Optional];
            [y, converted] = prodserver.mcp.internal.plainDefinition(x);
            test.verifyEqual(y.signatures.t.input.kind, ["Required", "Optional"]);
            test.verifyEqual(converted, ".signatures.t.input.kind: " + ...
                class(ParameterKind.Required));
        end

        function textComparesWithMembers(test)
            % Why text is enough for readers that compare (MATLAB documents
            % comparing enumeration members with text).
            import prodserver.mcp.internal.r1_7_1.internal.ParameterKind
            x.kind = [ParameterKind.Required, ParameterKind.Optional];
            y = prodserver.mcp.internal.plainDefinition(x);
            test.verifyEqual(y.kind == ParameterKind.Optional, [false, true]);
        end

        function enumerationsInCellsAndStructArraysAreConverted(test)
            k = prodserver.mcp.internal.r1_7_1.internal.ParameterKind.Optional;
            x.list = {1, {k}};
            x.many = struct("v", {2, k});
            [y, converted] = prodserver.mcp.internal.plainDefinition(x, "def");
            test.verifyEqual(y.list{2}{1}, "Optional");
            test.verifyEqual(y.many(2).v, "Optional");
            test.verifyEqual(y.many(1).v, 2);
            test.verifyEqual(converted, ["def.list{2}{1}"; "def.many(2).v"] + ": " + class(k));
        end

        function anEmptyEnumerationBecomesEmptyText(test)
            % Saved, it would still name the class, which load must resolve.
            x.kind = prodserver.mcp.internal.r1_7_1.internal.ParameterKind.empty(1, 0);
            [y, converted] = prodserver.mcp.internal.plainDefinition(x);
            test.verifyEqual(y.kind, strings(1, 0));
            test.verifyNumElements(converted, 1);
        end

        function anotherFrameworkEnumerationIsConvertedToo(test)
            x.encoding = prodserver.mcp.internal.r1_7_1.WireEncoding.Invertible;
            y = prodserver.mcp.internal.plainDefinition(x);
            test.verifyEqual(y.encoding, "Invertible");
        end

        function aFrameworkObjectIsReportedNotChanged(test)
            % No safe text form, so build refuses to save it.
            x.uri = prodserver.mcp.internal.r1_7_1.io.uri.Literal("x", "literal:42");
            [y, converted, others] = prodserver.mcp.internal.plainDefinition(x);
            test.verifyEmpty(converted);
            test.verifyEqual(others, ".uri: " + class(x.uri));
            test.verifyClass(y.uri, class(x.uri));
        end

        function tablesAndTimetablesAreSearched(test)
            % Defensive: only a hand-built definition= could hold one (review,
            % product 11); resource contents must be text, uint8 or a function.
            k = prodserver.mcp.internal.r1_7_1.internal.ParameterKind.Optional;
            x.t = table([k; k], [1; 2], VariableNames=["Kind", "N"]);
            x.tt = timetable(datetime(2026, 11, [19; 20]), {k; 3}, VariableNames="C");
            [y, converted] = prodserver.mcp.internal.plainDefinition(x, "r");
            test.verifyEqual(y.t.Kind, ["Optional"; "Optional"]);
            test.verifyEqual(y.t.N, [1; 2], "plain columns stay");
            test.verifyEqual(y.tt.C, {"Optional"; 3});
            test.verifyEqual(converted, ["r.t.Kind"; "r.tt.C{1}"] + ": " + class(k));
        end

        function dictionaryKeysAndValuesAreSearched(test)
            k = prodserver.mcp.internal.r1_7_1.internal.ParameterKind.Required;
            x.byKind = dictionary(k, 1);
            x.ofKind = dictionary("a", k);
            [y, converted] = prodserver.mcp.internal.plainDefinition(x);
            test.verifyEqual(keys(y.byKind), "Required");
            test.verifyEqual(values(y.ofKind), "Required");
            test.verifyEqual(converted, [".byKind.keys"; ".ofKind.values"] + ": " + class(k));
        end

        function mapValuesAreSearchedWithoutChangingTheCallers(test)
            k = prodserver.mcp.internal.r1_7_1.internal.ParameterKind.Optional;
            m = containers.Map(["a", "b"], {k, 2});
            [y, converted] = prodserver.mcp.internal.plainDefinition(struct("m", m));
            test.verifyEqual(y.m("a"), "Optional");
            test.verifyEqual(y.m("b"), 2);
            test.verifyEqual(converted, ".m(a): " + class(k));
            test.verifyClass(m("a"), class(k), "the caller's Map, a handle, is unchanged");
        end

        function aFrameworkObjectInAContainerIsReported(test)
            uri = prodserver.mcp.internal.r1_7_1.io.uri.Literal("x", "literal:42");
            x.t = table({uri}, VariableNames="U");
            x.d = dictionary("u", {uri});
            [~, converted, others] = prodserver.mcp.internal.plainDefinition(x);
            test.verifyEmpty(converted);
            test.verifyEqual(others, [".t.U{1}"; ".d.values{1}"] + ": " + class(uri));
        end

        function plainContainersAreUnchanged(test)
            x.t = table([1; 2], ["a"; "b"]);
            x.d = dictionary(["a", "b"], [1, 2]);
            x.e = dictionary();
            x.m = containers.Map("a", 1);
            [y, converted, others] = prodserver.mcp.internal.plainDefinition(x);
            test.verifyEqual(y.t, x.t);
            test.verifyEqual(y.d, x.d);
            test.verifyEqual(y.e, x.e);
            test.verifySameHandle(y.m, x.m, "an unchanged Map isn't copied");
            test.verifyEmpty([converted; others]);
        end

        function matlabsOwnClassesAreLeftAlone(test)
            % import= saves matlab.io.ImportOptions; they come from the Runtime.
            x.importer.signal = delimitedTextImportOptions;
            x.when = datetime(2026, 11, 19);
            [y, converted, others] = prodserver.mcp.internal.plainDefinition(x);
            test.verifyEqual(y, x);
            test.verifyEmpty([converted; others]);
        end
    end
end
