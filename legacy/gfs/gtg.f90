!--------------------------------------------------------------
subroutine smooth(nlon, nlat, nlev, var, wgt)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(inout) :: var
   real,                              intent(in)    :: wgt

   integer :: i, j, k, ip1, im1
   real :: wgt2
   real, dimension(nlon, nlat) :: tmp

   wgt2 = 1.0 - wgt
   
   do k = 1, nlev
      do j = 2, nlat - 1
         i = 1
         ip1 = 2
         im1 = nlon
         tmp(i,j) = wgt * var(i,j,k) + wgt2 * (var(ip1,j,k) + var(im1,j,k))

         do i = 2, nlon - 1
            tmp(i,j) = wgt * var(i,j,k) + wgt2 * (var(i+1,j,k) + var(i-1,j,k))
         end do

         i = nlon
         ip1 = 1
         im1 = nlon - 1
         tmp(i,j) = wgt * var(i,j,k) + wgt2 * (var(ip1,j,k) + var(im1,j,k))
      end do

      do i = 1, nlon
         tmp(i,1) = var(i,1,k)
         tmp(i,nlat) = var(i,nlat,k)
      end do

      do j = 2, nlat - 1
      do i = 1, nlon
         var(i,j,k) = wgt * tmp(i,j) + wgt2 * (tmp(i,j+1) + tmp(i,j-1))
      end do
      end do
   end do

end subroutine smooth
!--------------------------------------------------------------
!
! http://www.cgd.ucar.edu/staff/islas/teaching/3_Circulation_Vorticity_PV.pdf
! vorticity = (p v / p lamda - (p (u*cos(phi)) /p phi) / cos(phi))/r
! lamda - longitude
! phi - latitude
! r - earth radius
!
!--------------------------------------------------------------
subroutine calculate_vorticity(nlon, nlat, nlev, u, v, lon, lat, vor)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: u, v
   real, dimension(nlon),             intent(in)  :: lon
   real, dimension(nlat),             intent(in)  :: lat
   real, dimension(nlon, nlat, nlev), intent(out) :: vor

   integer :: i, j, k, ip1, im1
   real    :: pi, deg2arc, r, one_over_r, phi, delt_phi, delt_lamda
   real    :: omega

   real, dimension(nlat) :: cosphi

   real, dimension(nlon, nlat) :: ucosphi
   
   r = 6371.0 * 1000.0
  !r = 6371.0 * 1000.0 / 100000.0
  !r = 63.71
   pi = 4.0 * atan(1.0)
   deg2arc = pi / 180.0
   one_over_r = 180.0 / (r * pi)

   delt_phi = lat(3) - lat(1)
   delt_lamda = lon(3) - lon(1)

   do j = 1, nlat
      cosphi(j) = cos(lat(j) * deg2arc)
   end do

   do k = 1, nlev
      do j = 1, nlat
      do i = 1, nlon
         ucosphi(i,j) = u(i,j,k) * cosphi(j)
      end do
      end do

      do j = 2, nlat - 1
         i = 1
         ip1 = 2
         im1 = nlon
         vor(i,j,k) = one_over_r * ((v(ip1,j,k) - v(im1,j,k)) / delt_lamda &
                    - (ucosphi(i,j+1) - ucosphi(i,j-1)) / delt_phi)
        !vor(i,j,k) = one_over_r * ((v(ip1,j,k) - v(im1,j,k)) / (delt_lamda * cosphi(j)) &
        !           - (ucosphi(i,j+1) - ucosphi(i,j-1)) / (delt_phi * cosphi(j)))

         do i = 2, nlon - 1
            vor(i,j,k) = one_over_r * ((v(i+1,j,k) - v(i-1,j,k)) / delt_lamda &
                       - (ucosphi(i,j+1) - ucosphi(i,j-1)) / delt_phi)
           !vor(i,j,k) = one_over_r * ((v(i+1,j,k) - v(i-1,j,k)) / (delt_lamda * cosphi(j)) &
           !           - (ucosphi(i,j+1) - ucosphi(i,j-1)) / (delt_phi * cosphi(j))) 
         end do

         i = nlon
         ip1 = 1
         im1 = nlon - 1
         vor(i,j,k) = one_over_r * ((v(ip1,j,k) - v(im1,j,k)) / delt_lamda &
                    - (ucosphi(i,j+1) - ucosphi(i,j-1)) / delt_phi)
        !vor(i,j,k) = one_over_r * ((v(ip1,j,k) - v(im1,j,k)) / (delt_lamda * cosphi(j)) &
        !           - (ucosphi(i,j+1) - ucosphi(i,j-1)) / (delt_phi * cosphi(j)))
      end do

      do i = 1, nlon
         vor(i,1,k) = vor(i,2,k)
         vor(i,nlat,k) = vor(i,nlat-1,k)
      end do
   end do
end subroutine calculate_vorticity

!--------------------------------------------------------------
!
! http://www.cgd.ucar.edu/staff/islas/teaching/3_Circulation_Vorticity_PV.pdf
! vorticity = (p v / p lamda - (p (u*cos(phi)) /p phi) / cos(phi))/r
! lamda - longitude
! phi - latitude
! r - earth radius
!
!--------------------------------------------------------------
subroutine calculate_absolute_vorticity(nlon, nlat, nlev, u, v, lon, lat, vor)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: u, v
   real, dimension(nlon),             intent(in)  :: lon
   real, dimension(nlat),             intent(in)  :: lat
   real, dimension(nlon, nlat, nlev), intent(out) :: vor

   integer :: i, j, k
   real    :: pi, deg2arc, omega

   real, dimension(nlat) :: cosphi, f
   
   pi = 4.0 * atan(1.0)
   deg2arc = pi / 180.0
   omega = 2.0 * pi / (24.0 * 3600.0)

   call calculate_vorticity(nlon, nlat, nlev, u, v, lon, lat, vor)

   do j = 1, nlat
     !f(j) = 2.0*omega*sin(lat(j) * deg2arc)
      f(j) = 2.0*omega*sin(lat(j) * deg2arc)*cos(lat(j) * deg2arc)
   end do

   do k = 1, nlev
   do j = 1, nlat
   do i = 1, nlon
      vor(i,j,k) = f(j) + vor(i,j,k)
   end do
   end do
   end do

end subroutine calculate_absolute_vorticity

!--------------------------------------------------------------
!
! https://en.wikipedia.org/wiki/Divergence
! div = (p u / p lamda + p (v*cos(phi)) / p phi ) / (r*cos(phi))
! lamda - longitude
! phi - latitude
! r - earth radius
!
!--------------------------------------------------------------
subroutine calculate_divergence(nlon, nlat, nlev, u, v, lon, lat, div)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: u, v
   real, dimension(nlon),             intent(in)  :: lon
   real, dimension(nlat),             intent(in)  :: lat
   real, dimension(nlon, nlat, nlev), intent(out) :: div

   integer :: i, j, k, ip1, im1
   real    :: pi, deg2arc, r, one_over_r, phi, delt_phi, delt_lamda
   real    :: cosphi(nlat)
   real    :: vcosphi(nlon, nlat)
   
   r = 6371.0 * 1000.0
  !r = 6371.0 * 1000.0 / 100000.0
  !r = 63.71
   pi = 4.0 * atan(1.0)
   deg2arc = pi / 180.0

   delt_phi = lat(3) - lat(1)
   delt_lamda = lon(3) - lon(1)

  !write(unit=0, fmt='(6x,a,f8.2)') 'delt_phi = ', delt_phi
  !write(unit=0, fmt='(6x,a,f8.2)') 'delt_lamda = ', delt_lamda

  !Calculate quadratic polynomial values.

   do j = 1, nlat
      cosphi(j) = cos(lat(j) * deg2arc)
   end do

   do k = 1, nlev
      do j = 1, nlat
      do i = 1, nlon
         vcosphi(i,j) = v(i,j,k) * cosphi(j)
      end do
      end do

      do j = 2, nlat - 1
         one_over_r = 180.0 / (r * pi * cosphi(j))

         i = 1
         ip1 = 2
         im1 = nlon
         div(i,j,k) = one_over_r * ((u(ip1,j,k) - u(im1,j,k)) / delt_lamda &
                    + (vcosphi(i,j+1) - vcosphi(i,j-1)) / delt_phi)
        !div(i,j,k) = one_over_r * ((u(ip1,j,k) - u(im1,j,k)) / (delt_lamda * cosphi(j)) &
        !           + (vcosphi(i,j+1) - vcosphi(i,j-1)) / (delt_phi * cosphi(j)))

         do i = 2, nlon - 1
            div(i,j,k) = one_over_r * ((v(i+1,j,k) - v(i-1,j,k)) / delt_lamda &
                       + (vcosphi(i,j+1) - vcosphi(i,j-1)) / delt_phi)
           !div(i,j,k) = one_over_r * ((v(i+1,j,k) - v(i-1,j,k)) / (delt_lamda * cosphi(j)) &
           !           + (vcosphi(i,j+1) - vcosphi(i,j-1)) / (delt_phi * cosphi(j)))
         end do

         i = nlon
         ip1 = 1
         im1 = nlon - 1
         div(i,j,k) = one_over_r * ((v(ip1,j,k) - v(im1,j,k)) / delt_lamda &
                    + (vcosphi(i,j+1) - vcosphi(i,j-1)) / delt_phi)
        !div(i,j,k) = one_over_r * ((v(ip1,j,k) - v(im1,j,k)) / (delt_lamda * cosphi(j)) &
        !           + (vcosphi(i,j+1) - vcosphi(i,j-1)) / (delt_phi * cosphi(j)))
      end do

      do i = 1, nlon
         div(i,1,k) = 0.0
         div(i,nlat,k) = 0.0
      end do
   end do

end subroutine calculate_divergence

!--------------------------------------------------------------
!
! https://www.aviationweather.gov/exp/ellrod/info.php?mdl=NAM
! Shearing deformation = (p v / p lamda + (p (u*cos(phi)) /p phi) / cos(phi))/r
! lamda - longitude
! phi - latitude
! r - earth radius
!
!--------------------------------------------------------------
subroutine calculate_shearing_deformation(nlon, nlat, nlev, u, v, lon, lat, dsh)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: u, v
   real, dimension(nlon),             intent(in)  :: lon
   real, dimension(nlat),             intent(in)  :: lat
   real, dimension(nlon, nlat, nlev), intent(out) :: dsh

   integer :: i, j, k, ip1, im1
   real    :: pi, deg2arc, r, one_over_r, phi, delt_phi, delt_lamda
   real    :: cosphi(nlat)
   real    :: ucosphi(nlon, nlat)
   
   r = 6371.0 * 1000.0
  !r = 6371.0 * 1000.0 / 100000.0
  !r = 63.71
   pi = 4.0 * atan(1.0)
   deg2arc = pi / 180.0
   one_over_r = 180.0 / (r * pi)

   delt_phi = lat(3) - lat(1)
   delt_lamda = lon(3) - lon(1)

  !Calculate quadratic polynomial values.

   do j = 1, nlat
      cosphi(j) = cos(lat(j) * deg2arc)
   end do

   do k = 1, nlev
      do j = 1, nlat
      do i = 1, nlon
         ucosphi(i,j) = u(i,j,k) * cosphi(j)
      end do
      end do

      do j = 2, nlat - 1
         i = 1
         ip1 = 2
         im1 = nlon
         dsh(i,j,k) = one_over_r * ((v(ip1, j, k) - v(im1, j, k)) / delt_lamda &
                    + (ucosphi(i, j+1) - ucosphi(i, j-1)) / delt_phi)
        !dsh(i,j,k) = one_over_r * ((v(ip1, j, k) - v(im1, j, k)) / (delt_lamda * cosphi(j)) &
        !           + (ucosphi(i, j+1) - ucosphi(i, j-1)) / (delt_phi * cosphi(j)))

         do i = 2, nlon - 1
            dsh(i,j,k) = one_over_r * ((v(i+1, j,k) - v(i-1, j,k)) / delt_lamda &
                       + (ucosphi(i, j+1) - ucosphi(i, j-1)) / delt_phi) 
           !dsh(i,j,k) = one_over_r * ((v(i+1, j,k) - v(i-1, j,k)) / (delt_lamda * cosphi(j)) &
           !           + (ucosphi(i, j+1) - ucosphi(i, j-1)) / (delt_phi * cosphi(j))) 
         end do

         i = nlon
         ip1 = 1
         im1 = nlon - 1
         dsh(i,j,k) = one_over_r * ((v(ip1, j,k) - v(im1, j,k)) / delt_lamda &
                    + (ucosphi(i, j+1) - ucosphi(i, j-1)) / delt_phi)
        !dsh(i,j,k) = one_over_r * ((v(ip1, j,k) - v(im1, j,k)) / (delt_lamda * cosphi(j)) &
        !           + (ucosphi(i, j+1) - ucosphi(i, j-1)) / (delt_phi * cosphi(j)))
      end do

      do i = 1, nlon
         dsh(i,1,k) = dsh(i,2,k)
         dsh(i,nlat,k) = dsh(i,nlat-1,k)
      end do
   end do

   call smooth(nlon, nlat, nlev, dsh, 0.5)

end subroutine calculate_shearing_deformation

!--------------------------------------------------------------
!
! stretching deformation = (p u / p lamda - p (v*cos(phi)) / p phi ) / (r*cos(phi))
! lamda - longitude
! phi - latitude
! r - earth radius
!
!--------------------------------------------------------------
subroutine calculate_stretching_deformation(nlon, nlat, nlev, u, v, lon, lat, dst)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: u, v
   real, dimension(nlon),             intent(in)  :: lon
   real, dimension(nlat),             intent(in)  :: lat
   real, dimension(nlon, nlat, nlev), intent(out) :: dst

   integer :: i, j, k, ip1, im1
   real    :: pi, deg2arc, r, one_over_r, phi, delt_phi, delt_lamda
   real    :: cosphi(nlat)
   real    :: vcosphi(nlon, nlat)
   
   r = 6371.0 * 1000.0
  !r = 6371.0 * 1000.0 / 100000.0
  !r = 63.71
   pi = 4.0 * atan(1.0)
   deg2arc = pi / 180.0

   delt_phi = lat(3) - lat(1)
   delt_lamda = lon(3) - lon(1)

   do j = 1, nlat
      cosphi(j) = cos(lat(j) * deg2arc)
   end do

   do k = 1, nlev
      do j = 1, nlat
      do i = 1, nlon
         vcosphi(i,j) = v(i,j,k) * cosphi(j)
      end do
      end do

      do j = 2, nlat - 1
         one_over_r = 180.0 / (r * pi * cosphi(j))

         i = 1
         ip1 = 2
         im1 = nlon
         dst(i,j,k) = one_over_r * ((u(ip1, j,k) - u(im1, j,k)) / delt_lamda &
                    - (vcosphi(i, j+1) - vcosphi(i, j-1)) / delt_phi)
        !dst(i,j,k) = one_over_r * ((u(ip1, j,k) - u(im1, j,k)) / (delt_lamda * cosphi(j)) &
        !           - (vcosphi(i, j+1) - vcosphi(i, j-1)) / (delt_phi * cosphi(j)))

         do i = 2, nlon - 1
            dst(i,j,k) = one_over_r * ((v(i+1, j,k) - v(i-1, j,k)) / delt_lamda &
                       - (vcosphi(i, j+1) - vcosphi(i, j-1)) / delt_phi)
           !dst(i,j,k) = one_over_r * ((v(i+1, j,k) - v(i-1, j,k)) / (delt_lamda * cosphi(j)) &
           !           - (vcosphi(i, j+1) - vcosphi(i, j-1)) / (delt_phi * cosphi(j)))
         end do

         i = nlon
         ip1 = 1
         im1 = nlon - 1
         dst(i,j,k) = one_over_r * ((v(ip1, j,k) - v(im1, j,k)) / delt_lamda &
                    - (vcosphi(i, j+1) - vcosphi(i, j-1)) / delt_phi)
        !dst(i,j,k) = one_over_r * ((v(ip1, j,k) - v(im1, j,k)) / (delt_lamda * cosphi(j)) &
        !           - (vcosphi(i, j+1) - vcosphi(i, j-1)) / (delt_phi * cosphi(j)))
      end do

      do i = 1, nlon
         dst(i,1,k) = dst(i,2,k)
         dst(i,nlat,k) = dst(i,nlat-1,k)
      end do
   end do

   call smooth(nlon, nlat, nlev, dst, 0.5)

end subroutine calculate_stretching_deformation

!--------------------------------------------------------------
!
! ccat = (g/T) * (abs_vor / f) * (V_vector dot gradient(abs(p T/p z)))
!
! V . delt T = (u/r) * p T / p lamda + (v/(r * cos(phi)) ( p (T cos(phi)) / p phi)
!
!--------------------------------------------------------------
subroutine calculate_ccat(nlon, nlat, nlev, u, v, t, vgt, lon, lat, ccat)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: u, v, t, vgt
   real, dimension(nlon),             intent(in)  :: lon
   real, dimension(nlat),             intent(in)  :: lat
   real, dimension(nlon, nlat, nlev), intent(out) :: ccat

   integer :: i, j, k, ip1, im1

   real    :: pi, deg2arc, r, one_over_r, phi, delt_phi, delt_lamda
   real    :: omega, adv, g

   real, dimension(nlat)       :: cosphi, f
   real, dimension(nlon, nlat) :: tcosphi
   real, dimension(nlon, nlat, nlev) :: vor
   
   r = 6371.0 * 1000.0
  !r = 6371.0 * 1000.0 / 100000.0
  !r = 63.71
   g = 9.80665
   pi = 4.0 * atan(1.0)
   deg2arc = pi / 180.0
   one_over_r = 180.0 / (r * pi)
   omega = 2.0 * pi / (24.0 * 3600.0)

   delt_phi = lat(3) - lat(1)
   delt_lamda = lon(3) - lon(1)

   call calculate_vorticity(nlon, nlat, nlev, u, v, lon, lat, vor)

   do j = 1, nlat
      cosphi(j) = cos(lat(j) * deg2arc)
      f(j) = 2.0*omega*sin(lat(j) * deg2arc)

      if(lat(j) <= 0.0) then
         if(lat(j) > (-15.0)) then
            f(j) = 2.0*omega*sin(-15.0 * deg2arc)
         end if
      else
         if(lat(j) < 15.0) then
            f(j) = 2.0*omega*sin(15.0 * deg2arc)
         end if
      end if
   end do

   do k = 1, nlev
      do j = 1, nlat
      do i = 1, nlon
         tcosphi(i,j) = vgt(i,j,k) * cosphi(j)
      end do
      end do

      do j = 2, nlat - 1
         i = 1
         ip1 = 2
         im1 = nlon
         adv = one_over_r * ( u(i,j,k) * (vgt(ip1,j,k) - vgt(im1,j,k)) / delt_lamda &
             + v(i,j,k) * (tcosphi(i,j+1) - tcosphi(i,j-1)) / delt_phi)
        !adv = one_over_r * ( u(i,j,k) * (vgt(ip1,j,k) - vgt(im1,j,k)) / (delt_lamda * cosphi(j)) &
        !    + v(i,j,k) * (tcosphi(i,j+1) - tcosphi(i,j-1)) / (delt_phi * cosphi(j)))

         ccat(i,j,k) = g * adv * vor(i,j,k) / (f(j) * t(i,j,k))

         do i = 2, nlon - 1
            adv = one_over_r * ( u(i,j,k) * (vgt(i+1,j,k) - vgt(i-1,j,k)) / delt_lamda &
                + v(i,j,k) * (tcosphi(i,j+1) - tcosphi(i,j-1)) / delt_phi)
           !adv = one_over_r * ( u(i,j,k) * (vgt(i+1,j,k) - vgt(i-1,j,k)) / (delt_lamda * cosphi(j)) &
           !    + v(i,j,k) * (tcosphi(i,j+1) - tcosphi(i,j-1)) / (delt_phi * cosphi(j)))

            ccat(i,j,k) = g * adv * vor(i,j,k) / (f(j) * t(i,j,k))
         end do

         i = nlon
         ip1 = 1
         im1 = nlon - 1

         adv = one_over_r * ( u(i,j,k) * (vgt(ip1,j,k) - vgt(im1,j,k)) / delt_lamda &
                   + v(i,j,k) * (tcosphi(i,j+1) - tcosphi(i,j-1)) / delt_phi)
        !adv = one_over_r * ( u(i,j,k) * (vgt(ip1,j,k) - vgt(im1,j,k)) / (delt_lamda * cosphi(j)) &
        !          + v(i,j,k) * (tcosphi(i,j+1) - tcosphi(i,j-1)) / (delt_phi * cosphi(j)))

         ccat(i,j,k) = g * adv * vor(i,j,k) / (f(j) * t(i,j,k))
      end do

      do i = 1, nlon
         ccat(i,1,k) = ccat(i,2,k)
         ccat(i,nlat,k) = ccat(i,nlat-1,k)
      end do
   end do

end subroutine calculate_ccat

!--------------------------------------------------------------
!
! grdient_flow = (u * (p u / p lamda) + v * (p (v*cos(phi)) /p phi) / cos(phi))/r
! lamda - longitude
! phi - latitude
! r - earth radius
!
!--------------------------------------------------------------
subroutine calculate_gradient_flow(nlon, nlat, nlev, u, v, lon, lat, gflow)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: u, v
   real, dimension(nlon),             intent(in)  :: lon
   real, dimension(nlat),             intent(in)  :: lat
   real, dimension(nlon, nlat, nlev), intent(out) :: gflow

   integer :: i, j, k, ip1, im1
   real    :: pi, deg2arc, r, one_over_r, phi, delt_phi, delt_lamda
   real    :: cosphi(nlat)
   real    :: vcosphi(nlon, nlat)
   
   r = 6371.0 * 1000.0
  !r = 6371.0 * 1000.0 / 100000.0
  !r = 63.71
   pi = 4.0 * atan(1.0)
   deg2arc = pi / 180.0
   one_over_r = 180.0 / (r * pi)

   delt_phi = lat(3) - lat(1)
   delt_lamda = lon(3) - lon(1)

   do j = 1, nlat
      cosphi(j) = cos(lat(j) * deg2arc)
   end do

   do k = 1, nlev
      do j = 1, nlat
      do i = 1, nlon
         vcosphi(i,j) = v(i,j,k) * cosphi(j)
      end do
      end do

      do j = 2, nlat - 1
         i = 1
         ip1 = 2
         im1 = nlon
         gflow(i,j,k) = one_over_r * (u(i,j,k) * (u(ip1,j,k) - u(im1,j,k)) / delt_lamda &
                      + v(i,j,k) * (vcosphi(i, j+1) - vcosphi(i, j-1)) / delt_phi)
        !gflow(i,j,k) = one_over_r * (u(i,j,k) * (u(ip1,j,k) - u(im1,j,k)) / (delt_lamda * cosphi(j)) &
        !           + v(i,j,k) * (vcosphi(i, j+1) - vcosphi(i, j-1)) / (delt_phi * cosphi(j)))

         do i = 2, nlon - 1
            gflow(i,j,k) = one_over_r * (u(i,j,k) * (u(i+1,j,k) - u(i-1,j,k)) / delt_lamda &
                         + v(i,j,k) * (vcosphi(i, j+1) - vcosphi(i, j-1)) / delt_phi)
           !gflow(i,j,k) = one_over_r * (u(i,j,k) * (u(i+1,j,k) - u(i-1,j,k)) / (delt_lamda * cosphi(j)) &
           !             + v(i,j,k) * (vcosphi(i, j+1) - vcosphi(i, j-1)) / (delt_phi * cosphi(j))) 
         end do

         i = nlon
         ip1 = 1
         im1 = nlon - 1
         gflow(i,j,k) = one_over_r * (u(i,j,k) * (u(ip1,j,k) - u(im1,j,k)) / delt_lamda &
                      + v(i,j,k) * (vcosphi(i, j+1) - vcosphi(i, j-1)) / delt_phi)
        !gflow(i,j,k) = one_over_r * (u(i,j,k) * (u(ip1,j,k) - u(im1,j,k)) / (delt_lamda * cosphi(j)) &
        !           + v(i,j,k) * (vcosphi(i, j+1) - vcosphi(i, j-1)) / (delt_phi * cosphi(j)))
      end do

      do i = 1, nlon
         gflow(i,1,k) = 0.0
         gflow(i,nlat,k) = 0.0
      end do
   end do

end subroutine calculate_gradient_flow

!--------------------------------------------------------------
!
! Calculate del phi:
!       del H (delt ^ 2 phi) = (p^2 H / p lamda^2
!                            + cos(phi) (p (cos(phi) p H / p phi) / p phi))
!                            / (r^2 * cos(phi)^2)
! H - geopotential
! lamda - longitude
! phi - latitude
! r - earth radius
!
!--------------------------------------------------------------
subroutine calculate_del_phi(nlon, nlat, nlev, h, lon, lat, del_h)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: h
   real, dimension(nlon),             intent(in)  :: lon
   real, dimension(nlat),             intent(in)  :: lat
   real, dimension(nlon, nlat, nlev), intent(out) :: del_h

   integer :: i, j, k, ip1, im1

   real    :: pi, deg2arc, r, one_over_r2, phi, delt_phi, delt_lamda, flon, flat
   real, dimension(nlat)       :: cosphi
   real, dimension(nlon, nlat) :: dhcosphi
   
   r = 6371.0 * 1000.0
  !r = 6371.0 * 1000.0 / 100000.0
  !r = 63.71
   pi = 4.0 * atan(1.0)
   deg2arc = pi / 180.0
   one_over_r2 = (180.0 / (r * pi)) * (180.0 / (r * pi))

   delt_phi = lat(3) - lat(1)
   delt_lamda = lon(3) - lon(1)

   do j = 1, nlat
      cosphi(j) = cos(lat(j) * deg2arc)
   end do

   do k = 1, nlev
      do j = 2, nlat - 1
      do i = 1, nlon
         dhcosphi(i,j) = cosphi(j) * (h(i, j+1, k) - h(i, j-1, k))
      end do
      end do

      do i = 1, nlon
         dhcosphi(i,1) = dhcosphi(i,2)
         dhcosphi(i,nlat) = dhcosphi(i,nlat-1)
      end do

      do j = 2, nlat - 1
         flon = one_over_r2 / (delt_lamda * delt_lamda)
         flat = one_over_r2 / (delt_phi   * delt_phi)
        !flon = one_over_r2 / (delt_lamda * cosphi(j) * delt_lamda * cosphi(j))
        !flat = one_over_r2 / (delt_phi   * cosphi(j) * delt_phi   * cosphi(j))

         i = 1
         ip1 = 2
         im1 = nlon
         del_h(i,j,k) = flon * (h(ip1,j,k) - 2.0*h(i,j,k) + h(im1,j,k)) &
                      - flat * (cosphi(j) * (dhcosphi(i,j+1) - dhcosphi(i,j-1)))

         do i = 2, nlon - 1
            del_h(i,j,k) = flon * (h(i+1,j,k) - 2.0*h(i,j,k) + h(i-1,j,k)) &
                         - flat * (cosphi(j) * (dhcosphi(i,j+1) - dhcosphi(i,j-1)))
         end do

         i = nlon
         ip1 = 1
         im1 = nlon - 1
         del_h(i,j,k) = flon * (h(ip1,j,k) - 2.0*h(i,j,k) + h(im1,j,k)) &
                      - flat * (cosphi(j) * (dhcosphi(i,j+1) - dhcosphi(i,j-1)))
      end do

      do i = 1, nlon
         del_h(i,1,k) = del_h(i,2,k)
         del_h(i,nlat,k) = del_h(i,nlat-1,k)
      end do
   end do

end subroutine calculate_del_phi

!--------------------------------------------------------------
!
! Calculate Jacobian:
!       J(u,v) = ((p u/p lamda) * (p v*cos(phi)/p phi)
!              -  (p u*cos(phi) / p phi) * (p v/p lamda))
!              / (r^2 * cos(phi)^2)
!
! u, v - wind component
! lamda - longitude
! phi - latitude
! r - earth radius
!
!--------------------------------------------------------------
subroutine calculate_jacobian(nlon, nlat, nlev, u, v, lon, lat, jacobian)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: u, v
   real, dimension(nlon),             intent(in)  :: lon
   real, dimension(nlat),             intent(in)  :: lat
   real, dimension(nlon, nlat, nlev), intent(out) :: jacobian

   integer :: i, j, k, ip1, im1

   real    :: pi, deg2arc, r, one_over_r2, phi, delt_phi, delt_lamda, fact
   real, dimension(nlat)       :: cosphi
   real, dimension(nlon, nlat) :: ucosphi, vcosphi
   
   r = 6371.0 * 1000.0
  !r = 6371.0 * 1000.0 / 100000.0
  !r = 63.71
   pi = 4.0 * atan(1.0)
   deg2arc = pi / 180.0
   one_over_r2 = (180.0 / (r * pi)) * (180.0 / (r * pi))

   delt_phi = lat(3) - lat(1)
   delt_lamda = lon(3) - lon(1)

   do j = 1, nlat
      cosphi(j) = cos(lat(j) * deg2arc)
   end do

   do k = 1, nlev
      do j = 1, nlat
      do i = 1, nlon
         ucosphi(i,j) = u(i,j,k) * cosphi(j)
         vcosphi(i,j) = v(i,j,k) * cosphi(j)
      end do
      end do

      do j = 2, nlat - 1
         fact = one_over_r2 / (delt_lamda * delt_phi)
        !fact = one_over_r2 / (delt_lamda * cosphi(j) * delt_phi * cosphi(j))

         i = 1
         ip1 = 2
         im1 = nlon
         jacobian(i,j,k) = fact * ((u(ip1,j,k) - u(im1,j,k)) * (vcosphi(i,j+1) - vcosphi(i,j-1)) &
                                 - (ucosphi(i,j+1) - ucosphi(i,j-1)) * (v(ip1,j,k) - v(im1,j,k)))

         do i = 2, nlon - 1
            jacobian(i,j,k) = fact * ((u(i+1,j,k) - u(i-1,j,k)) * (vcosphi(i,j+1) - vcosphi(i,j-1)) &
                                    - (ucosphi(i,j+1) - ucosphi(i,j-1)) * (v(i-1,j,k) - v(i-1,j,k)))
         end do

         i = nlon
         ip1 = 1
         im1 = nlon - 1
         jacobian(i,j,k) = fact * ((u(ip1,j,k) - u(im1,j,k)) * (vcosphi(i,j+1) - vcosphi(i,j-1)) &
                                 - (ucosphi(i,j+1) - ucosphi(i,j-1)) * (v(ip1,j,k) - v(im1,j,k)))
      end do

      do i = 1, nlon
         jacobian(i,1,k) = jacobian(i,2,k)
         jacobian(i,nlat,k) = jacobian(i,nlat-1,k)
      end do
   end do

end subroutine calculate_jacobian

!--------------------------------------------------------------
!
! Coriolis term:
!	ct = f * c_t - beta u
!
!--------------------------------------------------------------
subroutine calculate_coriolis_term(nlon, nlat, nlev, u, v, lon, lat, c_t)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: u, v
   real, dimension(nlon),             intent(in)  :: lon
   real, dimension(nlat),             intent(in)  :: lat
   real, dimension(nlon, nlat, nlev), intent(out) :: c_t

   integer :: i, j, k, ip1, im1
   real    :: pi, deg2arc, r, one_over_r, phi, omega
   real, dimension(nlat) :: f, beta
   real, dimension(nlon, nlat, nlev) :: vor
   
   r = 6371.0 * 1000.0
  !r = 6371.0 * 1000.0 / 100000.0
  !r = 63.71
   pi = 4.0 * atan(1.0)
   deg2arc = pi / 180.0
   one_over_r = 1.0 / r
   omega = 2.0 * pi / (24.0 * 3600.0)

   call calculate_vorticity(nlon, nlat, nlev, u, v, lon, lat, vor)

   do j = 1, nlat
      phi = lat(j) * deg2arc

      f(j) = 2.0 * omega * sin(phi)
      beta(j) = 2.0 * omega * cos(phi) * one_over_r
   end do

   do k = 1, nlev
   do j = 1, nlat
   do i = 1, nlon
      c_t(i,j,k) = f(j) * vor(i,j,k) - beta(j) * u(i,j,k)
   end do
   end do
   end do

end subroutine calculate_coriolis_term

!--------------------------------------------------------------
!
! tgrd = sqrt(((p T / p lamda)/r)^2
!            + (p (T cos(phi) / p phi)/(r * cos(phi)))^2)
!
!--------------------------------------------------------------
subroutine calculate_temperature_gradient(nlon, nlat, nlev, t, lon, lat, tgrd)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: t
   real, dimension(nlon),             intent(in)  :: lon
   real, dimension(nlat),             intent(in)  :: lat
   real, dimension(nlon, nlat, nlev), intent(out) :: tgrd

   integer :: i, j, k, ip1, im1

   real    :: pi, r, one_over_r, phi, delt_phi, delt_lamda, deg2arc

   real, dimension(nlon, nlat) :: tcosphi
   real, dimension(nlat)       :: cosphi
   
   r = 6371.0 * 1000.0
  !r = 6371.0 * 1000.0 / 100000.0
  !r = 63.71
   pi = 4.0 * atan(1.0)
   one_over_r = 180.0 / (r * pi)
   deg2arc = pi/180.0

   delt_phi = lat(3) - lat(1)
   delt_lamda = lon(3) - lon(1)

   do j = 1, nlat
      cosphi(j) = cos(lat(j) * deg2arc)
   end do

   do k = 1, nlev
      do j = 1, nlat
      do i = 1, nlon
         tcosphi(i,j) = t(i,j,k) * cosphi(j)
      end do
      end do

      do j = 2, nlat - 1
         i = 1
         ip1 = 2
         im1 = nlon
         tgrd(i,j,k) = one_over_r * sqrt(((t(ip1, j, k) - t(im1, j, k)) / delt_lamda)**2 &
                     + ((tcosphi(i, j+1) - tcosphi(i, j-1)) / delt_phi)**2)
        !            + ((tcosphi(i, j+1) - tcosphi(i, j-1)) / (delt_phi * cosphi(j)))**2)

         do i = 2, nlon - 1
            tgrd(i,j,k) = one_over_r * sqrt(((t(i+1, j, k) - t(i-1, j, k)) / delt_lamda)**2 &
                        + ((tcosphi(i, j+1) - tcosphi(i, j-1)) / delt_phi)**2)
           !            + ((tcosphi(i, j+1) - tcosphi(i, j-1)) / (delt_phi * cosphi(j)))**2)
         end do

         i = nlon
         ip1 = 1
         im1 = nlon - 1
         tgrd(i,j,k) = one_over_r * sqrt(((t(ip1, j, k) - t(im1, j, k)) / delt_lamda)**2 &
                     + ((tcosphi(i, j+1) - tcosphi(i, j-1)) / delt_phi)**2)
        !            + ((tcosphi(i, j+1) - tcosphi(i, j-1)) / (delt_phi * cosphi(j)))**2)
      end do

      do i = 1, nlon
         tgrd(i,1,k) = tgrd(i,2,k)
         tgrd(i,nlat,k) = tgrd(i,nlat-1,k)
      end do
   end do

end subroutine calculate_temperature_gradient

!--------------------------------------------------------------
!
! Calculate Vertical Wind Shear:
!       Sv = sqrt((p u/p z)^2 + (p v/ p z)^2)
!
!--------------------------------------------------------------
subroutine calculate_vertical_wind_shear(nlon, nlat, nlev, h, u, v, vws)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: h, u, v
   real, dimension(nlon, nlat, nlev), intent(out) :: vws

   integer :: i, j, k

   real, dimension(nlon, nlat, nlev) :: spd, sv2
   real  :: pfac, hdif

   real, parameter :: wcrit = 1.0e-6
   
   do k = 1, nlev
   do j = 1, nlat
   do i = 1, nlon
       spd(i,j,k) = u(i,j,k) * u(i,j,k) + v(i,j,k) * v(i,j,k)
   end do
   end do
   end do

   do k = 2, nlev
   do j = 1, nlat
   do i = 1, nlon
      hdif = h(i,j,k-1) - h(i,j,k)
      sv2(i,j,k) = (spd(i,j,k-1) - spd(i,j,k)) / hdif
   end do
   end do
   end do

   do j = 1, nlat
   do i = 1, nlon
      sv2(i,j,1) = sv2(i,j,2)
   end do
   end do

   do k = nlev - 1, 2, -1
   do j = 1, nlat
   do i = 1, nlon
      sv2(i,j,k) = 0.5 * (sv2(i,j,k-1) + sv2(i,j,k))
   end do
   end do
   end do

   do k = 1, nlev
   do j = 1, nlat
   do i = 1, nlon
      vws(i,j,k) = max(wcrit, sv2(i,j,k))
   end do
   end do
   end do

end subroutine calculate_vertical_wind_shear

!--------------------------------------------------------------
!
! Calculate DTF:
!       DTF = Km((c1/c3) Sv^2 - (c2/c3) N^2/Pr)
!
!--------------------------------------------------------------
subroutine calculate_DTF(nlon, nlat, nlev, h, t, u, v, prs, dtf)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: h, t, u, v
   real, dimension(nlev),             intent(in)  :: prs
   real, dimension(nlon, nlat, nlev), intent(out) :: dtf

   integer :: i, j, k

   real, dimension(nlon, nlat, nlev) :: theta, spd, n2, sv2
   real  :: pfac, hdif

   real, parameter :: wcrit = 1.0e-6
   real, parameter :: g = 9.80665   !(m/s^2)
   real, parameter :: c1 = 1.44
   real, parameter :: c2 = 1.0
   real, parameter :: c3 = 1.92
   real, parameter :: Km = 10.0
   real, parameter :: Pr = 0.90
   real, parameter :: RoverCp = 0.2858566 ! (R/Cp)
   real, parameter :: c1Oc3 = c1/c3
   real, parameter :: c2Oc3Pr = c2/(c3*Pr)
   
   do k = 1, nlev
      pfac = (100000./prs(k))**RoverCp
      do j = 1, nlat
      do i = 1, nlon
          spd(i,j,k) = u(i,j,k) * u(i,j,k) + v(i,j,k) * v(i,j,k)
          theta(i,j,k) = t(i,j,k) * pfac
      end do
      end do
   end do

   do k = 1, nlev - 1
   do j = 1, nlat
   do i = 1, nlon
      hdif = h(i,j,k) - h(i,j,k+1)
      sv2(i,j,k) = (spd(i,j,k) - spd(i,j,k+1))/hdif
      n2(i,j,k) = g * (theta(i,j,k) - theta(i,j,k+1)) &
          / (hdif*0.5*(theta(i,j,k) + theta(i,j,k+1)))
   end do
   end do
   end do

   do j = 1, nlat
   do i = 1, nlon
      sv2(i,j,nlev) = sv2(i,j,nlev-1)
      n2(i,j,nlev) = n2(i,j,nlev-1)

      dtf(i,j,1) = Km * (c1Oc3 * sv2(i,j,1) - c2Oc3Pr * n2(i,j,1))
      dtf(i,j,nlev) = Km * (c1Oc3 * sv2(i,j,nlev) - c2Oc3Pr * n2(i,j,nlev))
   end do
   end do

   do k = 2, nlev - 1
   do j = 1, nlat
   do i = 1, nlon
      dtf(i,j,k) = 0.5 * Km * (c1Oc3 * (sv2(i,j,k-1) + sv2(i,j,k)) &
                             - c2Oc3Pr * (n2(i,j,k-1) + n2(i,j,k)))
   end do
   end do
   end do

end subroutine calculate_DTF

!--------------------------------------------------------------
!
!--------------------------------------------------------------
subroutine calculate_scaled_index(nval, scales, vals, &
                                  nlon, nlat, nlev, &
                                  ori_field, scaled_field)
   implicit none

   integer, intent(in)  :: nval, nlon, nlat, nlev

   real, dimension(nval),             intent(in)  :: scales, vals
   real, dimension(nlon, nlat, nlev), intent(in)  :: ori_field
   real, dimension(nlon, nlat, nlev), intent(out) :: scaled_field

   integer :: i, j, k, n

   do k = 1, nlev
   do j = 1, nlat
   do i = 1, nlon
      if(ori_field(i,j,k) .le. vals(1)) then
         scaled_field(i,j,k) = scales(1)
      else if(ori_field(i,j,k) .ge. vals(nval)) then
         scaled_field(i,j,k) = scales(nval)
      else
         do n = 2, nval
            if(ori_field(i,j,k) .le. vals(n)) then
               scaled_field(i,j,k) = scales(n-1) + (ori_field(i,j,k) - vals(n-1)) &
                                   * (scales(n) - scales(n-1)) / (vals(n) - vals(n-1))
               exit
            end if
         end do
      end if
   end do
   end do
   end do

end subroutine calculate_scaled_index

!--------------------------------------------------------------
subroutine get_2d_scaled_index(nval, scales, vals, nlon, nlat, &
                               ori_field, scaled_field)
   implicit none

   integer, intent(in)  :: nval, nlon, nlat

   real, dimension(nval),       intent(in)  :: scales, vals
   real, dimension(nlon, nlat), intent(in)  :: ori_field
   real, dimension(nlon, nlat), intent(out) :: scaled_field

   integer :: i, j, n

   do j = 1, nlat
   do i = 1, nlon
      if(ori_field(i,j) .le. vals(1)) then
         scaled_field(i,j) = scales(1)
      else if(ori_field(i,j) .ge. vals(nval)) then
         scaled_field(i,j) = scales(nval)
      else
         do n = 2, nval
            if(ori_field(i,j) .le. vals(n)) then
               scaled_field(i,j) = scales(n-1) + (ori_field(i,j) - vals(n-1)) &
                                 * (scales(n) - scales(n-1)) / (vals(n) - vals(n-1))
               exit
            end if
         end do
      end if
   end do
   end do

end subroutine get_2d_scaled_index

!--------------------------------------------------------------
!
! Strcture Function = SIGMA (s(x,y)
!       s(x,y) = SIGMA (s(x,y) - s(x+i,y+j))^2
!
!--------------------------------------------------------------
subroutine calculate_structure_function(nlon, nlat, nlev, mlon, mlat, s, s_f)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev, mlon, mlat

   real, dimension(nlon, nlat, nlev), intent(in)  :: s
   real, dimension(nlon, nlat, nlev), intent(out) :: s_f

   integer :: i, j, k, m, n, ic, jc

   do k = 1, nlev
     !print *, "calculate_structure_function for level:", k
   do j = 1, nlat
   do i = 1, nlon
      s_f(i,j,k) = 0.0
   end do
   end do

   do j = 1, nlat
   do i = 1, nlon
      do n = -mlat, mlat
         jc = j + n
         if((jc .lt. 1) .or. (jc .gt. nlat)) cycle
            
         do m = -mlon, mlon
            ic = i + m
            if(ic .lt. 1) ic = ic + nlon
            if(ic .gt. nlon) ic = ic - nlon

            s_f(i,j,k) = s_f(i,j,k) + (s(i,j,k) - s(ic,jc,k))**2
         end do
      end do
   end do
   end do
   end do

end subroutine calculate_structure_function

!--------------------------------------------------------------
!
! Strcture Function = SIGMA (s(x,y)
!       s(x,y) = SIGMA (s(x,y) - s(x+i,y+j))^2
!
!--------------------------------------------------------------
subroutine calculate_sf_minus_lat_mean(nlon, nlat, mlon, mlat, s, s_f)
   implicit none

   integer, intent(in)  :: nlon, nlat, mlon, mlat

   real, dimension(nlon, nlat), intent(in)  :: s
   real, dimension(nlon, nlat), intent(out) :: s_f

   real, dimension(nlat) :: sa

   integer :: i, j, m, n, ic, jc

   do j = 1, nlat
      sa(j) = 0.0
      do i = 1, nlon
         sa(j) = sa(j) + s(i,j)
      end do
      sa(j) = sa(j) / real(nlon)
   end do

   do j = 1, nlat
   do i = 1, nlon
      s_f(i,j) = 0.0

      do n = -mlat, mlat
         jc = j + n
         if((jc .lt. 1) .or. (jc .gt. nlat)) cycle
            
         do m = -mlon, mlon
            ic = i + m
            if(ic .lt. 1) ic = ic + nlon
            if(ic .gt. nlon) ic = ic - nlon

           !s_f(i,j) = s_f(i,j) + (s(i,j) - s(ic, jc))**2
            s_f(i,j) = s_f(i,j) + (s(i,j) - s(ic, jc) &
                                - (sa(j) - sa(jc)))**2
         end do
      end do
   end do
   end do

end subroutine calculate_sf_minus_lat_mean

!--------------------------------------------------------------
!
! Vertical Strcture Function = s(z)
!       s(z) = SUM (s(z) - s(z+k))^2
!
!--------------------------------------------------------------
subroutine calculate_vsf(nlon, nlat, nlev, mlev, s, s_f)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev, mlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: s
   real, dimension(nlon, nlat, nlev), intent(out) :: s_f

   integer :: i, j, k, kc

   do kc = 1, nlev
   do j = 1, nlat
   do i = 1, nlon
      s_f(i,j,kc) = 0.0

      do k = kc-mlev, kc+mlev
         if((k .lt. 1) .or. (k .gt. nlev)) cycle
            
         s_f(i,j,kc) = s_f(i,j,kc) + (s(i,j,kc) - s(i, j, k))**2
      end do
   end do
   end do
   end do

end subroutine calculate_vsf

subroutine interpolate2pirep_site(nlon, nlat, lon, lat, &
                                  nobs, plat, plon, &
                                  var, vint)
   implicit none

   integer, intent(in)  :: nlon, nlat, nobs

   real, dimension(nlon),       intent(in)  :: lon
   real, dimension(nlat),       intent(in)  :: lat
   real, dimension(nobs),       intent(in)  :: plat, plon
   real, dimension(nlon, nlat), intent(in)  :: var
   real, dimension(nobs),       intent(out) :: vint

   integer :: i, j, n
   real    :: x, y, dx, dy

   do n = 1, nobs
      x = plon(n)/0.5
      y = (90.0+plat(n))/0.5
      i = int(x)
      j = int(y)
      dx = x - real(i)
      dy = y - real(j)
      vint(n) = (1.0-dx)*((1.0-dy)*var(i,  j) + dy*var(i,  j+1)) &
              +      dx *((1.0-dy)*var(i+1,j) + dy*var(i+1,j+1))
  end do

end subroutine interpolate2pirep_site

!--------------------------------------------------------------
!
! Calculate UV Pressure Shear:
!       ups = p u/p p
!       vps = p v/p p
!
!--------------------------------------------------------------
subroutine calculate_pressure_shear(nlon, nlat, nlev, u, v, prs, ups, vps)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: u, v
   real, dimension(nlev),             intent(in)  :: prs
   real, dimension(nlon, nlat, nlev), intent(out) :: ups, vps

   integer :: i, j, k

   real, dimension(nlon, nlat, nlev) :: theta, spd, n2, sv2
   real  :: pdif

   do k = nlev, 2, -1
      pdif = prs(k) - prs(k-1)
      do j = 1, nlat
      do i = 1, nlon
          ups(i,j,k) = (u(i,j,k) - u(i,j,k-1))/pdif
          vps(i,j,k) = (v(i,j,k) - v(i,j,k-1))/pdif
      end do
      end do
   end do

   do j = 1, nlat
   do i = 1, nlon
      ups(i,j,1) = ups(i,j,2)
      vps(i,j,1) = vps(i,j,2)
   end do
   end do

   do k = 2, nlev-1
   do j = 1, nlat
   do i = 1, nlon
      ups(i,j,k) = 0.5*(ups(i,j,k) + ups(i,j,k+1))
      vps(i,j,k) = 0.5*(vps(i,j,k) + vps(i,j,k+1))
   end do
   end do
   end do

end subroutine calculate_pressure_shear

!--------------------------------------------------------------
!
! Calculate Vertical gradient of temperature
!       vgt = (p t/p z)
!
!--------------------------------------------------------------
subroutine calculate_vertical_gradient(nlon, nlat, nlev, t, h, vgt)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: t, h
   real, dimension(nlon, nlat, nlev), intent(out) :: vgt

   integer :: i, j, k

   do k = 2, nlev
   do j = 1, nlat
   do i = 1, nlon
      vgt(i,j,k) = (t(i,j,k-1) - t(i,j,k)) / (h(i,j,k-1) - h(i,j,k))
   end do
   end do
   end do

   do j = 1, nlat
   do i = 1, nlon
      vgt(i,j,1) = vgt(i,j,2)
   end do
   end do

   do k = nlev - 1, 2, -1
   do j = 1, nlat
   do i = 1, nlon
      vgt(i,j,k) = 0.5 * (vgt(i,j,k-1) + vgt(i,j,k))
   end do
   end do
   end do

end subroutine calculate_vertical_gradient

!--------------------------------------------------------------
!
! Calculate RichardsonNumber:
!       Ri = N2/Sv2
!	N2 = (g/theta) * (p theta/p z)
!	Sv2 = (p u/p z)^2 + (p v/p z)^2
!
!--------------------------------------------------------------
subroutine calculate_RichardsonNumber(nlon, nlat, nlev, h, t, u, v, prs, ri)
   implicit none

   integer, intent(in)  :: nlon, nlat, nlev

   real, dimension(nlon, nlat, nlev), intent(in)  :: h, t, u, v
   real, dimension(nlev),             intent(in)  :: prs
   real, dimension(nlon, nlat, nlev), intent(out) :: ri

   integer :: i, j, k

   real, dimension(nlon, nlat, nlev) :: theta, spd

   real, parameter :: g = 9.80665   !(m/s^2)
   real, parameter :: sv2_min = 1.0e-6
   real, parameter :: RoverCp = 0.2858566 ! (R/Cp)

   real :: hdif, pfac, n2, sv2
   
   do k = 1, nlev
      pfac = (100000./prs(k))**RoverCp
      do j = 1, nlat
      do i = 1, nlon
          spd(i,j,k) = u(i,j,k)*u(i,j,k) + v(i,j,k)*v(i,j,k)
          theta(i,j,k) = t(i,j,k) * pfac
      end do
      end do
   end do

  !call calculate_vertical_wind_shear(nlon, nlat, nlev, h, u, v, sv2)
  !calculate_vertical_gradient(nlon, nlat, nlev, theta, h, n2)

   do k = 2, nlev
   do j = 1, nlat
   do i = 1, nlon
      hdif = h(i,j,k-1) - h(i,j,k)
      sv2 = spd(i,j,k-1) - spd(i,j,k)   ! / (hdif * hdif)
      n2 = g * (theta(i,j,k-1) - theta(i,j,k)) &
          / (0.5*(theta(i,j,k-1) + theta(i,j,k))) ! / hdif
      if(sv2 .lt. sv2_min) sv2 = sv2_min

      ri(i,j,k) = n2 * hdif / sv2
   end do
   end do
   end do

   do j = 1, nlat
   do i = 1, nlon
      ri(i,j,1) = ri(i,j,2)
   end do
   end do

   do k = nlev-1, 2, -1
   do j = 1, nlat
   do i = 1, nlon
      ri(i,j,k) = 0.5*(ri(i,j,k) + ri(i,j,k+1))
   end do
   end do
   end do

end subroutine calculate_RichardsonNumber

