function fix_fx85_import(model)
% FIX_FX85_IMPORT Repair the UFACTORY 850 model created by smimport.
%   Run from the matlab folder after each full import, with the model open:
%       fix_fx85_import            % uses 'FX85_M'
%   1. Reads the geometry from ufactory850/*.sldprt. The exporter names STEP
%      files after the SolidWorks configuration, whose name it writes as "??",
%      so those files are never created.
%   2. Removes the Cartesian joint across the already fixed base.
%   3. Loads the model data through fx85_params, so the joint angles are q from
%      rotations.m and World is DH frame 0. Limits each joint to smiData.qlim.
%   4. Points gravity along -z to match.
%   The model is changed in memory only; save it yourself afterwards.
if nargin < 1, model = 'FX85_M'; end
load_system(model);
model = get_param(model, 'Name');

solids = find_system(model, 'LookUnderMasks', 'all', 'RegExp', 'on', ...
    'ExtGeomFileName', '^FX85_P\d\d_.*\.STEP$');
for i = 1:numel(solids)
    part = regexp(get_param(solids{i}, 'ExtGeomFileName'), '^FX85_P\d\d', 'match', 'once');
    file = ['ufactory850/' part '.sldprt'];
    assert(isfile(file), 'Cannot find %s. Run this from the matlab folder.', file);
    set_param(solids{i}, 'ExtGeomFileName', file);
end

% Only remove the joint if the base is also fixed through Transform1
blocks = {'Cartesian', 'Transform'};
removed = false;
if all(cellfun(@(b) getSimulinkBlockHandle([model '/' b]) > 0, [blocks {'Transform1'}]))
    for i = 1:numel(blocks)
        block = [model '/' blocks{i}];
        lines = get_param(block, 'LineHandles');
        lines = [lines.LConn lines.RConn];
        delete_line(lines(lines > 0));
        delete_block(block);
    end
    removed = true;
end
joints = {'Revolute','Revolute1','Revolute2','Revolute3','Revolute4','Revolute5'};
for i = 1:6
    set_param([model '/' joints{i}], ...
        'LowerLimitSpecify', 'on', 'LowerLimitBoundUnits', 'deg', ...
        'LowerLimitBound', sprintf('smiData.qlim(%d,1)', i), ...
        'UpperLimitSpecify', 'on', 'UpperLimitBoundUnits', 'deg', ...
        'UpperLimitBound', sprintf('smiData.qlim(%d,2)', i));
end

set_param([model '/MechanismConfiguration'], ...
    'GravityVector', '[0 0 -9.80665]', 'GravityVectorUnits', 'm/s^2');

% Take smiData from fx85_params instead of directly from the exported data file
ws = get_param(model, 'ModelWorkspace');
ws.DataSource = 'MATLAB Code';
ws.MATLABCode = 'smiData = fx85_params;';
ws.reload;

fprintf('%d geometry files fixed, redundant base joint removed: %d, joint limits and gravity set\n', numel(solids), removed);
end
