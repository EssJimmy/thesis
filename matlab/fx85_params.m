function smiData = fx85_params
% FX85_PARAMS Data for the FX85_M model, with joint angles equal to q in rotations.m.
%   Loads the exported FX85_M_DataFile and redefines the joint frames so that
%   each Revolute Joint angle is q(i), including its sign and zero. The base is
%   placed so that World is DH frame 0: z along joint 1, x forward. Also adds:
%       smiData.qlim    joint limits [min max] in deg, same values as rotations.m
%   The start pose is q = 0; change smiData.RevoluteJoint(i).Rz.Pos (deg).
%   Masses and inertias are left exactly as exported.
FX85_M_DataFile;    % creates smiData

% CAD joint angle = s*q + offset (deg). Joint 1 is zero along the base x axis.
s      = [1 1 -1 -1 -1 -1];
offset = [0 0 0 -90 -90 0];

flip = diag([1 -1 -1]);    % 180 deg about x: reverses the joint axis
ids  = string({smiData.RigidTransform.ID});
jids = string({smiData.RevoluteJoint.ID});
for i = 1:6
    pair = sprintf('[FX85_P%02d-1:-:FX85_P%02d-1]', i, i+1);
    b = find(ids == "B" + pair);
    f = find(ids == "F" + pair);
    j = find(jids == pair);
    assert(isscalar(b) && isscalar(f) && j == i, ...
        'Joint %d was exported differently. Check FX85_M_DataFile.', i);

    Rb = axang2R(smiData.RigidTransform(b)) * rotz3(offset(i));
    Rf = axang2R(smiData.RigidTransform(f));
    if s(i) < 0
        Rb = Rb * flip;
        Rf = Rf * flip;
    end
    smiData.RigidTransform(b) = setR(smiData.RigidTransform(b), Rb);
    smiData.RigidTransform(f) = setR(smiData.RigidTransform(f), Rf);
    smiData.RevoluteJoint(i).Rz.Pos = 0;    % deg
end

% Place the base: World is DH frame 0, with the joint 2 axis at height d1
d1 = 0.364;                          % m, d(1) in rotations.m
Rw = [1 0 0; 0 0 -1; 0 1 0];         % part FX85_P01 has x forward and y up
B1 = tform(smiData.RigidTransform(ids == "B[FX85_P01-1:-:FX85_P02-1]"));
F1 = tform(smiData.RigidTransform(ids == "F[FX85_P01-1:-:FX85_P02-1]"));
B2 = tform(smiData.RigidTransform(ids == "B[FX85_P02-1:-:FX85_P03-1]"));
J2 = B1 / F1 * B2;
z1 = B1(1:3,3);
p2 = B1(1:3,4) + z1 * (z1.' * (J2(1:3,4) - B1(1:3,4)));   % joint 2 height on axis 1
g = find(ids == "RootGround[FX85_P01-1]");
assert(isscalar(g), 'RootGround was not found in FX85_M_DataFile.');
smiData.RigidTransform(g) = setR(smiData.RigidTransform(g), Rw);
smiData.RigidTransform(g).translation = ([0; 0; d1] - Rw*p2).';

smiData.qlim = [-360  360;
                -132  132;
                -242  3.5;
                -360  360;
                -124  124;
                -360  360];    % deg
end

function R = rotz3(deg)
R = [cosd(deg) -sind(deg) 0; sind(deg) cosd(deg) 0; 0 0 1];
end

function T = tform(t)
T = [axang2R(t), t.translation(:); 0 0 0 1];
end

function R = axang2R(t)
R = eye(3);
n = norm(t.axis);
if n > 0
    k = t.axis / n;
    K = [0 -k(3) k(2); k(3) 0 -k(1); -k(2) k(1) 0];
    R = R + sin(t.angle)*K + (1 - cos(t.angle))*K^2;
end
end

function t = setR(t, R)
% Axis-angle through the quaternion's largest component, safe near 180 deg
M = [trace(R),       R(3,2)-R(2,3),          R(1,3)-R(3,1),          R(2,1)-R(1,2);
     R(3,2)-R(2,3),  2*R(1,1)-trace(R),      R(1,2)+R(2,1),          R(1,3)+R(3,1);
     R(1,3)-R(3,1),  R(1,2)+R(2,1),          2*R(2,2)-trace(R),      R(2,3)+R(3,2);
     R(2,1)-R(1,2),  R(1,3)+R(3,1),          R(2,3)+R(3,2),          2*R(3,3)-trace(R)];
[V, D] = eig((M + M')/2);
[~, k] = max(diag(D));
quat = V(:,k) / norm(V(:,k));
if quat(1) < 0, quat = -quat; end
n = norm(quat(2:4));
t.angle = 2*atan2(n, quat(1));
if n > 0, t.axis = quat(2:4).' / n; else, t.axis = [0 0 1]; end
end
