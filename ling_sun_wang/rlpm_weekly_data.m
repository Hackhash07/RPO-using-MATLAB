function D=rlpm_weekly_data(paths,treasuryFile)
% All price/yield dates parsed explicitly; no silent forward fills of stocks.
% Calendar weeks Monday-Sunday. Always exclude last possibly partial week.
n=numel(paths);
for i=1:n
    [d,p]=readSeries(paths{i},false);
    if i==1
        dates=d; prices=p;
    else
        [dates,ia,ib]=intersect(dates,d,'sorted');
        prices=[prices(ia,:),p(ib)];
    end
end
assert(numel(dates)>10,'Insufficient aligned daily price history.');
week=dates-days(mod(weekday(dates)-2,7));
[~,last]=unique(week,'last'); last=sort(last);
last=last(1:end-1); % never use potentially incomplete final calendar week
wd=dates(last); wp=prices(last,:);
assert(numel(wd)>12,'Insufficient complete weeks.');
assert(all(days(diff(week(last)))==7),'Missing complete calendar week; inspect the input data.');
[yd,y]=readSeries(treasuryFile,true);
% For each observed weekly close, use most recent yield dated strictly BEFORE
% that close; this conservative convention avoids ambiguous release timing.
asof=zeros(numel(wd),1); sourceDate=NaT(numel(wd),1);
for i=1:numel(wd)
    j=find(yd<wd(i),1,'last');
    if isempty(j)||days(wd(i)-yd(j))>14
        asof(i)=NaN;
    else
        asof(i)=y(j)/100; sourceDate(i)=yd(j);
    end
end
first=find(isfinite(asof),1,'first');
assert(~isempty(first),'No overlapping Treasury history.');
wd=wd(first:end); wp=wp(first:end,:); asof=asof(first:end); sourceDate=sourceDate(first:end);
assert(all(isfinite(asof)),'Treasury quote missing or over 14 calendar days old.');
% Weekly ACT/365 simple carry proxy, using only prior endpoint yield.
rf=asof(1:end-1).*days(diff(wd))/365;
R=wp(2:end,:)./wp(1:end-1,:)-1;
assert(all(isfinite(R(:)))&&all(R(:)>-1)&&all(rf>-1));
D=struct('dates',wd,'prices',wp,'returns',R,'logReturns',log1p(R), ...
    'rf',rf,'yieldAsOf',asof,'yieldDate',sourceDate);
end

function [d,x]=readSeries(file,isYield)
assert(isfile(file),'Missing CSV: %s',file);
t=readtable(file,'TextType','string','VariableNamingRule','preserve');
names=lower(regexprep(string(t.Properties.VariableNames),'[^a-zA-Z0-9]',''));
id=find(names=="date",1); assert(~isempty(id),'Date column missing in %s',file);
if isYield
    candidates=["yield","price","close","rate","value"];
else
    candidates=["adjclose","adjustedclose","price","close"];
end
ix=[];
for c=candidates
    ix=find(names==c,1);
    if ~isempty(ix), break; end
end
assert(~isempty(ix),'No supported price/yield column in %s',file);
raw=t{:,id}; val=t{:,ix};
if isdatetime(raw), d=dateshift(raw,'start','day');
else
    raw=strip(string(raw)); d=NaT(size(raw));
    fmts=["yyyy-MM-dd","MM/dd/yyyy","dd-MMM-yyyy","MMM dd, yyyy","dd MMM yyyy"];
    for f=fmts
        missing=isnat(d);
        if ~any(missing), break; end
        % parse each value so mixed or malformed rows cannot silently disappear
        for j=find(missing(:))'
            try
                d(j)=datetime(raw(j),'InputFormat',char(f),'Locale','en_US');
            catch
            end
        end
    end
end
if isnumeric(val), x=double(val); else, x=str2double(erase(strip(string(val)),[",","%"])); end
d=d(:); x=x(:);
assert(all(~isnat(d))&&all(isfinite(x)),'Invalid date/value in %s',file);
assert(numel(unique(d))==numel(d),'Duplicate dates in %s',file);
if ~isYield, assert(all(x>0),'Nonpositive price in %s',file); end
[d,ord]=sort(d); x=x(ord);
end
