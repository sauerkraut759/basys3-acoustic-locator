import math

d = 0.15
fs = 100_000_000
c = 343.0
paso_deg = 10

dn_max = round((d * fs) / c)
n_angulos = (180 // paso_deg) + 1

print(f"dN_max = {dn_max}")

print(f"idx\t|\tphi\t|\ttheta\t|\tref_dn")


for idx in range(n_angulos):
    phi = idx * paso_deg
    theta = phi - 90
    ref_dn = round(dn_max * math.sin(math.radians(theta)))
    print(f"{idx}\t|\t{phi}°\t|\t{theta}°\t|\t{ref_dn}")
