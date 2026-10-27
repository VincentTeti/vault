# Security groups open to the whole internet on SSH (22), RDP (3389) or all ports.
# Protocol "-1" means all traffic and has no port numbers at all.
.SecurityGroups[]
| select(any(.IpPermissions[];
    (any(.IpRanges[]?; .CidrIp == "0.0.0.0/0") or any(.Ipv6Ranges[]?; .CidrIpv6 == "::/0"))
    and (.IpProtocol == "-1"
         or (.IpProtocol == "tcp"
             and ((.FromPort <= 22 and .ToPort >= 22)
               or (.FromPort <= 3389 and .ToPort >= 3389))))))
| .GroupId
