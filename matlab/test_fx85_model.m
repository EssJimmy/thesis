function test_fx85_model(model, n)
% TEST_FX85_MODEL Compare the Simscape arm with T06 from rotations.m.
%   Run from the matlab folder. Uses q = 0 and n random poses within the limits.
%   World must be DH frame 0. The CAD flange frame differs from frame 6 by a
%   constant, which is fitted, so this does not check d(6) of the DH table.
if nargin < 1, model = 'FX85_M'; end
if nargin < 2, n = 200; end
load_system(model);
[T06fun, qlimRad] = dhModel;
p = fx85_params;
assert(max(abs(p.qlim - rad2deg(qlimRad)), [], 'all') < 1e-9, ...
    'Limits in fx85_params and rotations.m differ.');

ks = simscape.multibody.KinematicsSolver(model);
world = [model '/World/W'];
flange = [model '/FX85_P07_1_RIGID/Transform/F'];
addFrameVariables(ks, 'p', 'Translation', world, flange);
addFrameVariables(ks, 'r', 'Rotation', world, flange);
joints = jointPositionVariables(ks);
addTargetVariables(ks, joints.ID);
addOutputVariables(ks, ["p.Translation."+["x" "y" "z"] "r.Rotation."+["x" "y" "z"]]);

rng(1);
q = [zeros(6,1), p.qlim(:,1) + rand(6,n).*diff(p.qlim,1,2)];    % deg
N = n + 1;
Rm = zeros(3,3,N); pm = zeros(3,N); Rd = Rm; pd = pm;
for k = 1:N
    [out, status] = solve(ks, q(:,k));
    assert(status == 1, 'Kinematics failed at pose %d.', k);
    pm(:,k) = 1000*out(1:3);
    Rm(:,:,k) = rx(out(4))*ry(out(5))*rz(out(6));
    T = T06fun(deg2rad(q(:,k)));
    Rd(:,:,k) = T(1:3,1:3); pd(:,k) = T(1:3,4);
end

Rc = Rd(:,:,1)' * Rm(:,:,1);                % constant flange frame difference
angErr = zeros(1,N); A = zeros(3*N,3); b = zeros(3*N,1);
for k = 1:N
    E = (Rd(:,:,k)*Rc)' * Rm(:,:,k);
    angErr(k) = atan2d(norm([E(3,2)-E(2,3) E(1,3)-E(3,1) E(2,1)-E(1,2)])/2, (trace(E)-1)/2);
    r = 3*k-2:3*k;
    A(r,:) = Rd(:,:,k);
    b(r) = pm(:,k) - pd(:,k);
end
x = A\b;                                    % CAD flange point in DH frame 6
posErr = vecnorm(reshape(b - A*x, 3, []));
fprintf('%d poses: max orientation error %.2e deg\n', N, max(angErr));
fprintf('position error: max %.3f mm, mean %.3f mm\n', max(posErr), mean(posErr));
fprintf('flange point offset in the DH flange frame: [%.3f %.3f %.3f] mm\n', x);
assert(max(angErr) < 1e-3 && max(posErr) < 1, 'The model does not match rotations.m.');
disp('Model matches rotations.m');
end

function [f, lim] = dhModel
evalc('rotations');
f = matlabFunction(T06, 'Vars', {q});
lim = qlim;
end

function R = rx(a), R = [1 0 0; 0 cosd(a) -sind(a); 0 sind(a) cosd(a)]; end
function R = ry(a), R = [cosd(a) 0 sind(a); 0 1 0; -sind(a) 0 cosd(a)]; end
function R = rz(a), R = [cosd(a) -sind(a) 0; sind(a) cosd(a) 0; 0 0 1]; end
