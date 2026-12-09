function [scale,fee,turnover]=rlpm_boundary(holdings,target,theta)
% Find post-fee wealth V such that V + theta*sum(abs(V*w_i-x_i))=W.
% Only risky assets are charged. No funding injection.
holdings=holdings(:); target=target(:);
assert(numel(holdings)==numel(target)&&all(holdings>=-1e-8)&&all(target>=0));
assert(abs(sum(target)-1)<1e-8&&theta>=0&&theta<1);
W=sum(holdings); assert(W>0);
lo=0; hi=W;
for k=1:80
    mid=(lo+hi)/2;
    if mid+theta*sum(abs(mid*target(2:end)-holdings(2:end)))>W
        hi=mid;
    else, lo=mid;
    end
end
scale=(lo+hi)/2;
traded=sum(abs(scale*target(2:end)-holdings(2:end)));
fee=theta*traded; turnover=traded/W;
assert(abs(scale+fee-W)<1e-10*max(1,W));
end
