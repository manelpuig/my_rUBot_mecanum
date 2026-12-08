from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument, IncludeLaunchDescription
from launch.launch_description_sources import PythonLaunchDescriptionSource
from launch.substitutions import Command, LaunchConfiguration, PathJoinSubstitution
from launch_ros.actions import Node
from launch_ros.substitutions import FindPackageShare


def generate_launch_description():
    bringup_launch_dir = PathJoinSubstitution([
        FindPackageShare('my_robot_bringup'), 'launch'
    ])

    robot_description = Command([
        'xacro ',
        PathJoinSubstitution([
            FindPackageShare('my_robot_description'),
            'urdf',
            LaunchConfiguration('robot_model'),
        ]),
    ])

    return LaunchDescription([
        DeclareLaunchArgument('robot_model', default_value='rubot/rubot_mecanum.urdf.xacro'),
        DeclareLaunchArgument('mecanum_serial_port', default_value='/dev/ttyACM0'),
        DeclareLaunchArgument('rplidar_serial_port', default_value='/dev/ttyUSB0'),
        DeclareLaunchArgument('rplidar_frame_id', default_value='base_scan'),
        Node(
            package='robot_state_publisher',
            executable='robot_state_publisher',
            name='robot_state_publisher',
            output='screen',
            parameters=[{'robot_description': robot_description}],
        ),
        IncludeLaunchDescription(
            PythonLaunchDescriptionSource(
                PathJoinSubstitution([bringup_launch_dir, 'robot_driver_hw.launch.py'])
            ),
            launch_arguments={
                'mecanum_serial_port': LaunchConfiguration('mecanum_serial_port'),
            }.items(),
        ),
        IncludeLaunchDescription(
            PythonLaunchDescriptionSource(
                PathJoinSubstitution([
                    FindPackageShare('orbbec_camera'), 'launch', 'dabai.launch.py'
                ])
            )
        ),
        IncludeLaunchDescription(
            PythonLaunchDescriptionSource(
                PathJoinSubstitution([bringup_launch_dir, 'rplidar_hw.launch.py'])
            ),
            launch_arguments={
                'rplidar_serial_port': LaunchConfiguration('rplidar_serial_port'),
                'rplidar_frame_id': LaunchConfiguration('rplidar_frame_id'),
            }.items(),
        ),
    ])
